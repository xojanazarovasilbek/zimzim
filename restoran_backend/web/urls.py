from django.urls import path

from . import views

app_name = 'web'

urlpatterns = [
    path('', views.home, name='home'),
    path('login/', views.login_view, name='login'),
    path('logout/', views.logout_view, name='logout'),

    path('owner/', views.owner_restaurants, name='owner'),
    path('owner/<int:pk>/payments/', views.owner_payments, name='owner_payments'),

    path('manager/staff/', views.manager_staff, name='staff'),
    path('manager/shift/', views.manager_shift, name='shift'),
    path('manager/menu/', views.manager_menu, name='menu'),
    path('manager/tables/', views.manager_tables, name='tables'),
    path('manager/orders/', views.manager_orders, name='orders'),
    path('manager/stats/', views.manager_stats, name='stats'),

    path('kitchen/', views.kitchen, name='kitchen'),
    path('waiter/', views.waiter_tables, name='waiter'),
    path('waiter/table/<int:pk>/', views.waiter_table, name='waiter_table'),
    path('cashier/', views.cashier, name='cashier'),
]
