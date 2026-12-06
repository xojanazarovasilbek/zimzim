from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    ROLES = [
        ('manager', 'Manager'),
        ('waiter', 'Waiter'),
        ('cashier', 'Cashier'),
    ]
    role = models.CharField(max_length=20, choices=ROLES, default='waiter')
    phone = models.CharField(max_length=30, blank=True, null=True)

    def save(self, *args, **kwargs):
        if self.is_superuser:
            self.role = 'manager'
        super().save(*args, **kwargs)
