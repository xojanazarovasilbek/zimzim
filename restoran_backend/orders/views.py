from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response

from restaurants.models import MenuItem

from .models import Order, OrderItem, Payment
from .serializers import OrderSerializer, PaymentSerializer


class OrderViewSet(viewsets.ModelViewSet):
    queryset = Order.objects.select_related('table').prefetch_related('items__menu_item')
    serializer_class = OrderSerializer

    @action(detail=False, methods=['get'])
    def stats(self, request):
        from django.db.models import F, Sum
        from django.utils import timezone

        today = timezone.localdate()
        paid = Payment.objects.filter(created_at__date=today)
        top = (OrderItem.objects.values(name=F('menu_item__name'))
               .annotate(qty=Sum('quantity')).order_by('-qty')[:5])
        return Response({
            'today_revenue': float(paid.aggregate(s=Sum('amount'))['s'] or 0),
            'total_revenue': float(Payment.objects.aggregate(s=Sum('amount'))['s'] or 0),
            'today_orders': Order.objects.filter(created_at__date=today).count(),
            'active_orders': Order.objects.exclude(status='paid').count(),
            'paid_orders': Order.objects.filter(status='paid').count(),
            'top_items': list(top),
        })

    @action(detail=False, methods=['get'])
    def active_orders(self, request):
        orders = self.get_queryset().exclude(status='paid').order_by('-created_at')
        return Response(self.get_serializer(orders, many=True).data)

    @action(detail=True, methods=['post'])
    def add_item(self, request, pk=None):
        order = self.get_object()
        try:
            menu_item = MenuItem.objects.get(pk=request.data.get('menu_item_id'))
        except MenuItem.DoesNotExist:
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


class PaymentViewSet(viewsets.ModelViewSet):
    queryset = Payment.objects.all().order_by('-created_at')
    serializer_class = PaymentSerializer

    def perform_create(self, serializer):
        payment = serializer.save()
        order = payment.order
        order.status = 'paid'
        order.save()
        order.table.is_available = True
        order.table.save()
