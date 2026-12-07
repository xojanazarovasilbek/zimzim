from django.contrib import admin

from .models import (Floor, MenuCategory, MenuItem, Restaurant, RestaurantTable,
                     SubscriptionPayment)

admin.site.register([Restaurant, SubscriptionPayment, Floor, RestaurantTable, MenuCategory,
                     MenuItem])
