from datetime import timedelta

from django.db.models import Sum
from django.utils import timezone
from rest_framework import serializers

from .models import (Floor, MenuCategory, MenuItem, Restaurant, RestaurantTable, Shift,
                     SubscriptionPayment)


class ShiftSerializer(serializers.ModelSerializer):
    staff = serializers.PrimaryKeyRelatedField(many=True, read_only=True)
    is_open = serializers.SerializerMethodField()

    class Meta:
        model = Shift
        fields = ['id', 'opened_at', 'closed_at', 'is_open', 'staff']

    def get_is_open(self, obj):
        return obj.closed_at is None


class SubscriptionPaymentSerializer(serializers.ModelSerializer):
    class Meta:
        model = SubscriptionPayment
        fields = ['id', 'amount', 'months', 'note', 'created_at']
        read_only_fields = ['created_at']

    def validate_months(self, value):
        if value < 1:
            raise serializers.ValidationError('Kamida 1 oy')
        return value


class RestaurantSerializer(serializers.ModelSerializer):
    subscription_ok = serializers.BooleanField(read_only=True)
    staff_count = serializers.SerializerMethodField()
    total_paid = serializers.SerializerMethodField()
    trial_days = serializers.IntegerField(write_only=True, required=False, default=30)

    class Meta:
        model = Restaurant
        fields = ['id', 'name', 'monthly_fee', 'is_active', 'paid_until', 'subscription_ok',
                  'staff_count', 'total_paid', 'trial_days', 'created_at']
        read_only_fields = ['paid_until', 'created_at']

    def get_staff_count(self, obj):
        return obj.staff.count()

    def get_total_paid(self, obj):
        return float(obj.subscription_payments.aggregate(s=Sum('amount'))['s'] or 0)

    def create(self, validated_data):
        days = validated_data.pop('trial_days', 30)
        validated_data['paid_until'] = timezone.localdate() + timedelta(days=days)
        return super().create(validated_data)

    def update(self, instance, validated_data):
        validated_data.pop('trial_days', None)
        return super().update(instance, validated_data)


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
    photo = serializers.FileField(write_only=True, required=False)

    class Meta:
        model = MenuItem
        fields = ['id', 'category', 'name', 'description', 'price', 'image', 'photo',
                  'is_available']

    def to_representation(self, instance):
        data = super().to_representation(instance)
        if instance.photo:
            request = self.context.get('request')
            url = instance.photo.url
            data['image'] = request.build_absolute_uri(url) if request else url
        return data


class MenuCategorySerializer(serializers.ModelSerializer):
    items = MenuItemSerializer(many=True, read_only=True)

    class Meta:
        model = MenuCategory
        fields = ['id', 'name', 'items']

