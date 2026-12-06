from rest_framework import serializers

from .models import Floor, MenuCategory, MenuItem, RestaurantTable


class RestaurantTableSerializer(serializers.ModelSerializer):
    class Meta:
        model = RestaurantTable
        fields = ['id', 'floor', 'table_number', 'capacity', 'is_available']


class FloorSerializer(serializers.ModelSerializer):
    tables = RestaurantTableSerializer(many=True, read_only=True)

    class Meta:
        model = Floor
        fields = ['id', 'name', 'order', 'tables']


class MenuItemSerializer(serializers.ModelSerializer):
    class Meta:
        model = MenuItem
        fields = ['id', 'category', 'name', 'description', 'price', 'image', 'is_available']


class MenuCategorySerializer(serializers.ModelSerializer):
    items = MenuItemSerializer(many=True, read_only=True)

    class Meta:
        model = MenuCategory
        fields = ['id', 'name', 'items']
