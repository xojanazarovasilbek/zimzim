from rest_framework import permissions, viewsets
from rest_framework.decorators import action
from rest_framework.response import Response

from .models import Floor, MenuCategory, MenuItem, RestaurantTable
from .serializers import (FloorSerializer, MenuCategorySerializer,
                          MenuItemSerializer, RestaurantTableSerializer)


class ManagerWriteOrReadOnly(permissions.BasePermission):
    def has_permission(self, request, view):
        if not request.user.is_authenticated:
            return False
        if request.method in permissions.SAFE_METHODS:
            return True
        return request.user.role == 'manager'


class FloorViewSet(viewsets.ModelViewSet):
    queryset = Floor.objects.prefetch_related('tables')
    serializer_class = FloorSerializer
    permission_classes = [ManagerWriteOrReadOnly]


class TableViewSet(viewsets.ModelViewSet):
    serializer_class = RestaurantTableSerializer

    def get_permissions(self):
        if self.action == 'mark_available':
            return [permissions.IsAuthenticated()]
        return [ManagerWriteOrReadOnly()]

    def get_queryset(self):
        qs = RestaurantTable.objects.all()
        floor = self.request.query_params.get('floor')
        return qs.filter(floor_id=floor) if floor else qs

    @action(detail=True, methods=['post'])
    def mark_available(self, request, pk=None):
        table = self.get_object()
        table.is_available = True
        table.save()
        return Response(self.get_serializer(table).data)


class MenuCategoryViewSet(viewsets.ModelViewSet):
    queryset = MenuCategory.objects.prefetch_related('items')
    serializer_class = MenuCategorySerializer
    permission_classes = [ManagerWriteOrReadOnly]


class MenuItemViewSet(viewsets.ModelViewSet):
    queryset = MenuItem.objects.all()
    serializer_class = MenuItemSerializer
    permission_classes = [ManagerWriteOrReadOnly]
