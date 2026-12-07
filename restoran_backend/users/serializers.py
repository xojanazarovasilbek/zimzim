from rest_framework import serializers

from restaurants.models import MenuCategory, Restaurant

from .models import User


class UserSerializer(serializers.ModelSerializer):
    password = serializers.CharField(write_only=True, min_length=6)
    email = serializers.EmailField(required=False, allow_blank=True)
    restaurant = serializers.PrimaryKeyRelatedField(queryset=Restaurant.objects.all(),
                                                    required=False, allow_null=True)
    restaurant_name = serializers.CharField(source='restaurant.name', read_only=True,
                                            default=None)
    category = serializers.PrimaryKeyRelatedField(queryset=MenuCategory.objects.all(),
                                                  required=False, allow_null=True)
    category_name = serializers.CharField(source='category.name', read_only=True, default=None)

    class Meta:
        model = User
        fields = ['id', 'username', 'email', 'first_name', 'last_name',
                  'role', 'phone', 'password', 'restaurant', 'restaurant_name',
                  'category', 'category_name']

    def validate(self, attrs):
        actor = self.context['request'].user
        role = attrs.get('role') or (self.instance.role if self.instance else 'waiter')
        if role == 'owner':
            raise serializers.ValidationError({'role': 'Bu rolni berib bo\'lmaydi'})
        if actor.role == 'owner':
            if role != 'manager':
                raise serializers.ValidationError(
                    {'role': 'Dastur egasi faqat restoran menejerini yaratadi'})
            if not self.instance and not attrs.get('restaurant'):
                raise serializers.ValidationError({'restaurant': 'Restoranni tanlang'})
        else:
            attrs['restaurant'] = actor.restaurant
            category = attrs.get('category')
            if category and category.restaurant_id != actor.restaurant_id:
                raise serializers.ValidationError({'category': 'Kategoriya topilmadi'})
        if role != 'kitchen':
            attrs['category'] = None
        return attrs

    def create(self, validated_data):
        password = validated_data.pop('password')
        user = User(**validated_data)
        user.set_password(password)
        user.save()
        return user
