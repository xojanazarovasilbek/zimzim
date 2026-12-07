from datetime import timedelta

from django.db import migrations
from django.utils import timezone


def assign_default_restaurant(apps, schema_editor):
    Restaurant = apps.get_model('restaurants', 'Restaurant')
    Floor = apps.get_model('restaurants', 'Floor')
    MenuCategory = apps.get_model('restaurants', 'MenuCategory')
    User = apps.get_model('users', 'User')

    User.objects.filter(is_superuser=True).update(role='owner')
    staff = User.objects.filter(is_superuser=False, restaurant__isnull=True)
    if not (Floor.objects.filter(restaurant__isnull=True).exists()
            or MenuCategory.objects.filter(restaurant__isnull=True).exists()
            or staff.exists()):
        return
    restaurant = Restaurant.objects.create(
        name='Asosiy restoran', paid_until=timezone.localdate() + timedelta(days=30))
    Floor.objects.filter(restaurant__isnull=True).update(restaurant=restaurant)
    MenuCategory.objects.filter(restaurant__isnull=True).update(restaurant=restaurant)
    staff.update(restaurant=restaurant)


class Migration(migrations.Migration):
    dependencies = [
        ('users', '0002_user_category_user_restaurant_alter_user_role'),
        ('restaurants', '0002_restaurant_floor_restaurant_menucategory_restaurant_and_more'),
    ]

    operations = [migrations.RunPython(assign_default_restaurant, migrations.RunPython.noop)]
