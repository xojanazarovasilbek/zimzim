from django.db import transaction
from rest_framework import serializers

from restaurants.models import MenuItem, RestaurantTable
from restaurants.serializers import MenuItemSerializer, RestaurantTableSerializer

from .models import Order, OrderItem, Payment


class OrderItemSerializer(serializers.ModelSerializer):
    menu_item = MenuItemSerializer(read_only=True)

    class Meta:
        model = OrderItem
        fields = ['id', 'menu_item', 'quantity', 'price', 'status']


class OrderSerializer(serializers.ModelSerializer):
    table = serializers.PrimaryKeyRelatedField(queryset=RestaurantTable.objects.all())
    items = OrderItemSerializer(many=True, read_only=True)
    total_amount = serializers.DecimalField(max_digits=12, decimal_places=2, read_only=True)

    class Meta:
        model = Order
        fields = ['id', 'table', 'status', 'total_amount', 'items', 'created_at']
        read_only_fields = ['status']

    def to_representation(self, instance):
        data = super().to_representation(instance)
        data['table'] = RestaurantTableSerializer(instance.table).data
        return data

    @transaction.atomic
    def create(self, validated_data):
        user = self.context['request'].user
        if validated_data['table'].floor.restaurant_id != user.restaurant_id:
            raise serializers.ValidationError({'table': 'Stol topilmadi'})
        raw_items = self.initial_data.get('items', [])
        order = Order.objects.create(
            table=validated_data['table'],
            waiter=user,
        )
        for raw in raw_items:
            menu_id = raw.get('menu_item_id') or raw.get('menu_item')
            try:
                menu_item = MenuItem.objects.get(pk=menu_id, category__restaurant=user.restaurant)
            except MenuItem.DoesNotExist:
                raise serializers.ValidationError({'items': f'Menu {menu_id} topilmadi'})
            OrderItem.objects.create(
                order=order, menu_item=menu_item,
                quantity=int(raw.get('quantity', 1)), price=menu_item.price,
            )
        order.table.is_available = False
        order.table.save()
        return order


class PaymentSerializer(serializers.ModelSerializer):
    class Meta:
        model = Payment
        fields = ['id', 'order', 'amount', 'method', 'created_at']
