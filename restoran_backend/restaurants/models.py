from django.db import models


class Floor(models.Model):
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
    name = models.CharField(max_length=100)

    def __str__(self):
        return self.name


class MenuItem(models.Model):
    category = models.ForeignKey(MenuCategory, related_name='items', on_delete=models.CASCADE)
    name = models.CharField(max_length=150)
    description = models.TextField(blank=True)
    price = models.DecimalField(max_digits=10, decimal_places=2)
    image = models.CharField(max_length=500, blank=True, null=True)
    is_available = models.BooleanField(default=True)

    def __str__(self):
        return self.name
