from django.db import transaction
from django.db.models import Sum
from rest_framework import permissions, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.response import Response

from . import shifts
from .models import (Floor, MenuCategory, MenuItem, Restaurant, RestaurantTable, Shift,
                     SubscriptionPayment)
from .serializers import (FloorSerializer, MenuCategorySerializer, MenuItemSerializer,
                          RestaurantSerializer, RestaurantTableSerializer, ShiftSerializer,
                          SubscriptionPaymentSerializer)


class ManagerWriteOrReadOnly(permissions.BasePermission):
    def has_permission(self, request, view):
        if not request.user.is_authenticated or request.user.role == 'owner':
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        return request.user.role == 'manager'


class IsOwner(permissions.BasePermission):
    def has_permission(self, request, view):
        return bool(request.user.is_authenticated and request.user.role == 'owner')


class TenantQuerysetMixin:
    """Foydalanuvchi faqat o'z restoranining ma'lumotlarini ko'radi."""
    tenant_field = 'restaurant'

    def get_queryset(self):
        restaurant = self.request.user.restaurant
        qs = super().get_queryset()
        if restaurant is None:
            return qs.none()
        return qs.filter(**{self.tenant_field: restaurant})


class FloorViewSet(TenantQuerysetMixin, viewsets.ModelViewSet):
    queryset = Floor.objects.prefetch_related('tables')
    serializer_class = FloorSerializer
    permission_classes = [ManagerWriteOrReadOnly]

    def perform_create(self, serializer):
        serializer.save(restaurant=self.request.user.restaurant)


class TableViewSet(TenantQuerysetMixin, viewsets.ModelViewSet):
    queryset = RestaurantTable.objects.all()
    serializer_class = RestaurantTableSerializer
    tenant_field = 'floor__restaurant'

    def get_permissions(self):
        if self.action == 'mark_available':
            return [permissions.IsAuthenticated()]
        return [ManagerWriteOrReadOnly()]

    def get_queryset(self):
        qs = super().get_queryset()
        floor = self.request.query_params.get('floor')
        return qs.filter(floor_id=floor) if floor else qs

    def perform_create(self, serializer):
        if serializer.validated_data['floor'].restaurant_id != self.request.user.restaurant_id:
            raise ValidationError({'floor': 'Qavat topilmadi'})
        serializer.save()

    @action(detail=True, methods=['post'])
    def mark_available(self, request, pk=None):
        table = self.get_object()
        table.is_available = True
        table.save()
        return Response(self.get_serializer(table).data)


class MenuCategoryViewSet(TenantQuerysetMixin, viewsets.ModelViewSet):
    queryset = MenuCategory.objects.prefetch_related('items')
    serializer_class = MenuCategorySerializer
    permission_classes = [ManagerWriteOrReadOnly]

    def perform_create(self, serializer):
        serializer.save(restaurant=self.request.user.restaurant)


class MenuItemViewSet(TenantQuerysetMixin, viewsets.ModelViewSet):
    queryset = MenuItem.objects.all()
    serializer_class = MenuItemSerializer
    permission_classes = [ManagerWriteOrReadOnly]
    tenant_field = 'category__restaurant'

    def perform_create(self, serializer):
        if serializer.validated_data['category'].restaurant_id != self.request.user.restaurant_id:
            raise ValidationError({'category': 'Kategoriya topilmadi'})
        serializer.save()


class IsManager(permissions.BasePermission):
    def has_permission(self, request, view):
        return bool(request.user.is_authenticated and request.user.role == 'manager')


class ShiftViewSet(TenantQuerysetMixin, viewsets.ReadOnlyModelViewSet):
    """Menejer smena ochadi/yopadi va xodimlarni smenaga biriktiradi."""
    queryset = Shift.objects.prefetch_related('staff')
    serializer_class = ShiftSerializer
    permission_classes = [IsManager]

    def _staff_ids(self, request):
        ids = request.data.get('staff', [])
        if not isinstance(ids, list):
            raise ValidationError({'staff': 'Xodimlar ro\'yxati kerak'})
        return ids

    @action(detail=False, methods=['get'])
    def current(self, request):
        shift = request.user.restaurant.active_shift()
        return Response(ShiftSerializer(shift).data if shift else None)

    @action(detail=False, methods=['post'])
    def open(self, request):
        try:
            shift = shifts.open_shift(request.user.restaurant, request.user,
                                      self._staff_ids(request))
        except ValueError as e:
            raise ValidationError({'error': str(e)})
        return Response(ShiftSerializer(shift).data, status=201)

    @action(detail=False, methods=['post'])
    def set_staff(self, request):
        shift = request.user.restaurant.active_shift()
        if shift is None:
            raise ValidationError({'error': 'Ochiq smena yo\'q'})
        shifts.set_shift_staff(shift, self._staff_ids(request))
        return Response(ShiftSerializer(shift).data)

    @action(detail=False, methods=['post'])
    def close(self, request):
        shift = request.user.restaurant.active_shift()
        if shift is None:
            raise ValidationError({'error': 'Ochiq smena yo\'q'})
        shifts.close_shift(shift)
        return Response(ShiftSerializer(shift).data)


class RestaurantViewSet(viewsets.ModelViewSet):
    """Faqat dastur egasi: restoranlar, obuna to'lovlari, bloklash."""
    queryset = Restaurant.objects.all().order_by('id')
    serializer_class = RestaurantSerializer
    permission_classes = [IsOwner]

    @transaction.atomic
    def perform_create(self, serializer):
        serializer.save()

    @action(detail=True, methods=['post'])
    def pay(self, request, pk=None):
        restaurant = self.get_object()
        serializer = SubscriptionPaymentSerializer(data={
            'amount': request.data.get('amount', restaurant.monthly_fee),
            'months': request.data.get('months', 1),
            'note': request.data.get('note', ''),
        })
        serializer.is_valid(raise_exception=True)
        with transaction.atomic():
            serializer.save(restaurant=restaurant)
            restaurant.extend(serializer.validated_data['months'])
        return Response(self.get_serializer(restaurant).data)

    @action(detail=True, methods=['get'])
    def payments(self, request, pk=None):
        restaurant = self.get_object()
        data = SubscriptionPaymentSerializer(restaurant.subscription_payments.all(),
                                             many=True).data
        return Response(data)

    @action(detail=False, methods=['get'])
    def summary(self, request):
        total = SubscriptionPayment.objects.aggregate(s=Sum('amount'))['s'] or 0
        return Response({
            'restaurants': Restaurant.objects.count(),
            'active': sum(1 for r in Restaurant.objects.all() if r.subscription_ok),
            'total_paid': float(total),
        })
