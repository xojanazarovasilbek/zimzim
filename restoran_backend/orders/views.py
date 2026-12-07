from django.db.models import F, Sum
from django.utils import timezone
from rest_framework import permissions, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from restaurants.models import MenuItem
from restaurants.views import TenantQuerysetMixin

from .models import Order, OrderItem, Payment
from .serializers import OrderSerializer, PaymentSerializer

KITCHEN_ACTIONS = ('kitchen', 'mark_ready')


class StaffPermission(permissions.BasePermission):
    """Restoran xodimlari uchun; oshxona faqat o'z ekranidagi amallarni bajaradi."""

    def has_permission(self, request, view):
        user = request.user
        if not user.is_authenticated or user.role == 'owner':
            return False
        if user.role == 'kitchen':
            return getattr(view, 'action', None) in KITCHEN_ACTIONS
        return True


class OrderViewSet(TenantQuerysetMixin, viewsets.ModelViewSet):
    queryset = Order.objects.select_related('table').prefetch_related('items__menu_item')
    serializer_class = OrderSerializer
    permission_classes = [StaffPermission]
    tenant_field = 'table__floor__restaurant'

    @action(detail=False, methods=['get'])
    def stats(self, request):
        today = timezone.localdate()
        orders = self.get_queryset()
        paid = Payment.objects.filter(order__in=orders, created_at__date=today)
        top = (OrderItem.objects.filter(order__in=orders)
               .values(name=F('menu_item__name'))
               .annotate(qty=Sum('quantity')).order_by('-qty')[:5])
        return Response({
            'today_revenue': float(paid.aggregate(s=Sum('amount'))['s'] or 0),
            'total_revenue': float(Payment.objects.filter(order__in=orders)
                                   .aggregate(s=Sum('amount'))['s'] or 0),
            'today_orders': orders.filter(created_at__date=today).count(),
            'active_orders': orders.exclude(status='paid').count(),
            'paid_orders': orders.filter(status='paid').count(),
            'top_items': list(top),
        })

    @action(detail=False, methods=['get'])
    def active_orders(self, request):
        orders = self.get_queryset().exclude(status='paid').order_by('-created_at')
        return Response(self.get_serializer(orders, many=True).data)

    def _kitchen_items(self, order):
        category = self.request.user.category_id
        return [i for i in order.items.all()
                if i.status == 'new' and (category is None or i.menu_item.category_id == category)]

    @action(detail=False, methods=['get'])
    def kitchen(self, request):
        """Oshxona cheklari: faqat shu xodim kategoriyasidagi, hali tayyor bo'lmagan taomlar."""
        orders = self.get_queryset().exclude(status='paid').order_by('created_at')
        tickets = []
        for order in orders:
            items = self._kitchen_items(order)
            if not items:
                continue
            tickets.append({
                'id': order.id,
                'table': order.table.table_number,
                'waiter': (order.waiter.get_full_name() or order.waiter.username)
                if order.waiter else '',
                'created_at': order.created_at,
                'items': [{'id': i.id, 'name': i.menu_item.name, 'quantity': i.quantity}
                          for i in items],
            })
        return Response(tickets)

    @action(detail=True, methods=['post'])
    def mark_ready(self, request, pk=None):
        order = self.get_object()
        ids = [i.id for i in self._kitchen_items(order)]
        OrderItem.objects.filter(id__in=ids).update(status='ready', ready_at=timezone.now())
        return Response({'ready': len(ids)})

    @action(detail=True, methods=['post'])
    def add_item(self, request, pk=None):
        order = self.get_object()
        try:
            menu_item = MenuItem.objects.get(
                pk=request.data.get('menu_item_id'),
                category__restaurant=request.user.restaurant)
        except (MenuItem.DoesNotExist, ValueError):
            return Response({'error': 'Menu topilmadi'}, status=status.HTTP_400_BAD_REQUEST)
        OrderItem.objects.create(
            order=order, menu_item=menu_item,
            quantity=int(request.data.get('quantity', 1)), price=menu_item.price,
        )
        return Response(self.get_serializer(order).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=['post'])
    def complete(self, request, pk=None):
        order = self.get_object()
        order.status = 'completed'
        order.save()
        return Response(self.get_serializer(order).data)


class PaymentViewSet(TenantQuerysetMixin, viewsets.ModelViewSet):
    queryset = Payment.objects.all().order_by('-created_at')
    serializer_class = PaymentSerializer
    permission_classes = [StaffPermission]
    tenant_field = 'order__table__floor__restaurant'

    def perform_create(self, serializer):
        order = serializer.validated_data['order']
        if order.table.floor.restaurant_id != self.request.user.restaurant_id:
            raise ValidationError({'order': 'Zakaz topilmadi'})
        payment = serializer.save()
        order.status = 'paid'
        order.save()
        order.table.is_available = True
        order.table.save()
