from django.contrib import admin

from .models import Floor, MenuCategory, MenuItem, RestaurantTable

admin.site.register([Floor, RestaurantTable, MenuCategory, MenuItem])
