from datetime import timedelta

from django.db import models
from django.utils import timezone


class Restaurant(models.Model):
    name = models.CharField(max_length=150)
    monthly_fee = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    is_active = models.BooleanField(default=True)
    paid_until = models.DateField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.name

    @property
    def subscription_ok(self):
        return bool(self.is_active and self.paid_until
                    and self.paid_until >= timezone.localdate())

    def block_reason(self):
        if not self.is_active:
            return 'Restoran faoliyati to\'xtatilgan. Dastur egasi bilan bog\'laning.'
        if not self.subscription_ok:
            return 'Oylik to\'lov muddati tugagan. Dastur egasi bilan bog\'laning.'
        return None

    def extend(self, months):
        start = max(self.paid_until or timezone.localdate(), timezone.localdate())
        self.paid_until = start + timedelta(days=30 * months)
        self.save(update_fields=['paid_until'])


    def active_shift(self):
        return self.shifts.filter(closed_at__isnull=True).first()


class Shift(models.Model):
    """Ish smenasi: faqat ochiq smenaga biriktirilgan xodimlar tizimda ishlay oladi."""
    restaurant = models.ForeignKey(Restaurant, related_name='shifts', on_delete=models.CASCADE)
    opened_by = models.ForeignKey('users.User', null=True, blank=True, related_name='+',
                                  on_delete=models.SET_NULL)
    staff = models.ManyToManyField('users.User', related_name='shifts', blank=True)
    opened_at = models.DateTimeField(auto_now_add=True)
    closed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['-opened_at']


class SubscriptionPayment(models.Model):
    restaurant = models.ForeignKey(Restaurant, related_name='subscription_payments',
                                   on_delete=models.CASCADE)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    months = models.PositiveIntegerField(default=1)
    note = models.CharField(max_length=200, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-created_at']


class Floor(models.Model):
    restaurant = models.ForeignKey(Restaurant, related_name='floors', null=True,
                                   on_delete=models.CASCADE)
    name = models.CharField(max_length=100)
    order = models.IntegerField(default=0)

    class Meta:
        ordering = ['order', 'id']

    def __str__(self):
        return self.name


class RestaurantTable(models.Model):
    floor = models.ForeignKey(Floor, related_name='tables', on_delete=models.CASCADE)
    table_number = models.IntegerField()
    capacity = models.IntegerField(default=4)
    is_available = models.BooleanField(default=True)

    class Meta:
        ordering = ['table_number']

    def __str__(self):
        return f'Stol {self.table_number}'


class MenuCategory(models.Model):
    restaurant = models.ForeignKey(Restaurant, related_name='categories', null=True,
                                   on_delete=models.CASCADE)
    name = models.CharField(max_length=100)

    def __str__(self):
        return self.name


class MenuItem(models.Model):
    category = models.ForeignKey(MenuCategory, related_name='items', on_delete=models.CASCADE)
    name = models.CharField(max_length=150)
    description = models.TextField(blank=True)
    price = models.DecimalField(max_digits=10, decimal_places=2)
    image = models.CharField(max_length=500, blank=True, null=True)
    photo = models.FileField(upload_to='menu/', blank=True)
    is_available = models.BooleanField(default=True)

    def __str__(self):
        return self.name
