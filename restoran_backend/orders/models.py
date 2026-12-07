from decimal import Decimal

from django.conf import settings
from django.db import models

from restaurants.models import MenuItem, RestaurantTable


class Order(models.Model):
    STATUSES = [
        ('pending', 'Pending'),
        ('completed', 'Completed'),
        ('paid', 'Paid'),
    ]
    table = models.ForeignKey(RestaurantTable, related_name='orders', on_delete=models.PROTECT)
    waiter = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, blank=True,
                               on_delete=models.SET_NULL)
    status = models.CharField(max_length=20, choices=STATUSES, default='pending')
    created_at = models.DateTimeField(auto_now_add=True)

    @property
    def total_amount(self):
        return sum((i.price * i.quantity for i in self.items.all()), Decimal('0'))


class OrderItem(models.Model):
    order = models.ForeignKey(Order, related_name='items', on_delete=models.CASCADE)
    menu_item = models.ForeignKey(MenuItem, on_delete=models.PROTECT)
    quantity = models.PositiveIntegerField(default=1)
    price = models.DecimalField(max_digits=10, decimal_places=2)
    status = models.CharField(max_length=10, default='new',
                              choices=[('new', 'New'), ('ready', 'Ready')])
    ready_at = models.DateTimeField(null=True, blank=True)


class Payment(models.Model):
    order = models.ForeignKey(Order, related_name='payments', on_delete=models.CASCADE)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    method = models.CharField(max_length=20, default='cash')
    created_at = models.DateTimeField(auto_now_add=True)
