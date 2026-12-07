from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    ROLES = [
        ('owner', 'Owner'),
        ('manager', 'Manager'),
        ('waiter', 'Waiter'),
        ('cashier', 'Cashier'),
        ('kitchen', 'Kitchen'),
    ]
    role = models.CharField(max_length=20, choices=ROLES, default='waiter')
    phone = models.CharField(max_length=30, blank=True, null=True)
    restaurant = models.ForeignKey('restaurants.Restaurant', related_name='staff', null=True,
                                   blank=True, on_delete=models.CASCADE)
    # Oshxona xodimi qaysi kategoriya (masalan Shashlik) zakaslarini ko'radi; bo'sh bo'lsa hammasini
    category = models.ForeignKey('restaurants.MenuCategory', null=True, blank=True,
                                 on_delete=models.SET_NULL)

    def save(self, *args, **kwargs):
        if self.is_superuser:
            self.role = 'owner'
        super().save(*args, **kwargs)
