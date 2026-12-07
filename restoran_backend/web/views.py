from datetime import timedelta
from functools import wraps

from django.contrib import messages
from django.contrib.auth import authenticate, login, logout
from django.db import transaction
from django.db.models import F, Sum
from django.shortcuts import get_object_or_404, redirect, render
from django.utils import timezone

from orders.models import Order, OrderItem, Payment
from restaurants import shifts
from users.authentication import SHIFT_ROLES, access_block_reason
from restaurants.models import (Floor, MenuCategory, MenuItem, Restaurant, RestaurantTable,
                                SubscriptionPayment)
from users.models import User

HOME_BY_ROLE = {
    'owner': 'web:owner',
    'manager': 'web:staff',
    'waiter': 'web:waiter',
    'cashier': 'web:cashier',
    'kitchen': 'web:kitchen',
}
ROLE_NAMES = {'manager': 'Menejer', 'waiter': 'Ofitsiant', 'cashier': 'Kassir',
              'kitchen': 'Oshxona'}


def role_required(*roles):
    def decorator(view):
        @wraps(view)
        def wrapper(request, *args, **kwargs):
            user = request.user
            if not user.is_authenticated:
                return redirect('web:login')
            if user.role != 'owner':
                reason = access_block_reason(user)
                if reason:
                    logout(request)
                    messages.error(request, reason)
                    return redirect('web:login')
            if user.role not in roles:
                return redirect('web:home')
            return view(request, *args, **kwargs)
        return wrapper
    return decorator


def home(request):
    if not request.user.is_authenticated:
        return redirect('web:login')
    return redirect(HOME_BY_ROLE.get(request.user.role, 'web:login'))


def login_view(request):
    if request.method == 'POST':
        user = authenticate(request, username=request.POST.get('username'),
                            password=request.POST.get('password'))
        if user is None:
            messages.error(request, 'Login yoki parol noto\'g\'ri')
        else:
            reason = access_block_reason(user)
            if reason:
                messages.error(request, reason)
            else:
                login(request, user)
                return redirect('web:home')
    return render(request, 'web/login.html')


def logout_view(request):
    logout(request)
    return redirect('web:login')


# ---------- Dastur egasi ----------

@role_required('owner')
def owner_restaurants(request):
    if request.method == 'POST':
        action = request.POST.get('action')
        try:
            if action == 'add':
                name = request.POST['name'].strip()
                if not name:
                    raise ValueError('Restoran nomini kiriting')
                Restaurant.objects.create(
                    name=name, monthly_fee=request.POST.get('monthly_fee') or 0,
                    paid_until=timezone.localdate() + timedelta(days=30))
                messages.success(request, 'Restoran qo\'shildi (30 kun sinov muddati)')
            else:
                restaurant = get_object_or_404(Restaurant, pk=request.POST.get('id'))
                if action == 'pay':
                    months = max(int(request.POST.get('months') or 1), 1)
                    with transaction.atomic():
                        SubscriptionPayment.objects.create(
                            restaurant=restaurant, months=months,
                            amount=request.POST.get('amount') or restaurant.monthly_fee)
                        restaurant.extend(months)
                    messages.success(request, 'To\'lov qabul qilindi')
                elif action == 'toggle':
                    restaurant.is_active = not restaurant.is_active
                    restaurant.save(update_fields=['is_active'])
                elif action == 'delete':
                    restaurant.delete()
                elif action == 'add_manager':
                    _create_user(request, restaurant, 'manager')
                    messages.success(request, 'Menejer yaratildi')
        except Exception as e:
            messages.error(request, str(e))
        return redirect('web:owner')
    restaurants = Restaurant.objects.order_by('id')
    return render(request, 'web/owner.html', {
        'restaurants': restaurants,
        'total_paid': SubscriptionPayment.objects.aggregate(s=Sum('amount'))['s'] or 0,
    })


@role_required('owner')
def owner_payments(request, pk):
    restaurant = get_object_or_404(Restaurant, pk=pk)
    return render(request, 'web/owner_payments.html', {
        'restaurant': restaurant, 'payments': restaurant.subscription_payments.all()})


def _create_user(request, restaurant, role, category=None):
    username = request.POST.get('username', '').strip()
    password = request.POST.get('password', '')
    if len(username) < 3:
        raise ValueError('Login kamida 3 ta belgi')
    if len(password) < 6:
        raise ValueError('Parol kamida 6 ta belgi')
    if User.objects.filter(username=username).exists():
        raise ValueError('Bu login band')
    user = User(username=username, first_name=request.POST.get('first_name', ''),
                last_name=request.POST.get('last_name', ''), role=role,
                restaurant=restaurant, category=category if role == 'kitchen' else None)
    user.set_password(password)
    user.save()


# ---------- Smena ----------

@role_required('manager')
def manager_shift(request):
    restaurant = request.user.restaurant
    shift = restaurant.active_shift()
    if request.method == 'POST':
        action = request.POST.get('action')
        ids = request.POST.getlist('staff')
        try:
            if action == 'open':
                shifts.open_shift(restaurant, request.user, ids)
                messages.success(request, 'Smena ochildi')
            elif shift is None:
                raise ValueError('Ochiq smena yo\'q')
            elif action == 'save':
                shifts.set_shift_staff(shift, ids)
                messages.success(request, 'Smena xodimlari saqlandi')
            elif action == 'close':
                shifts.close_shift(shift)
                messages.success(request, 'Smena yopildi, xodimlar tizimdan chiqarildi')
        except Exception as e:
            messages.error(request, str(e))
        return redirect('web:shift')
    staff = User.objects.filter(restaurant=restaurant, role__in=SHIFT_ROLES).order_by('role', 'username')
    on_duty = set(shift.staff.values_list('pk', flat=True)) if shift else set()
    for u in staff:
        u.role_name = ROLE_NAMES.get(u.role, u.role)
        u.on_duty = u.pk in on_duty
    history = restaurant.shifts.filter(closed_at__isnull=False).prefetch_related('staff')[:15]
    return render(request, 'web/shift.html', {'shift': shift, 'staff': staff, 'history': history})




def _image_or_none(upload, required=False):
    if upload is None:
        if required:
            raise ValueError('Rasm tanlang')
        return ''
    if not upload.content_type.startswith('image/'):
        raise ValueError('Faqat rasm fayli yuklash mumkin')
    if upload.size > 5 * 1024 * 1024:
        raise ValueError('Rasm 5 MB dan oshmasligi kerak')
    return upload


# ---------- Menejer ----------

@role_required('manager')
def manager_staff(request):
    restaurant = request.user.restaurant
    if request.method == 'POST':
        try:
            if request.POST.get('action') == 'delete':
                get_object_or_404(User, pk=request.POST.get('id'),
                                  restaurant=restaurant).delete()
            elif request.POST.get('action') == 'set_role':
                member = get_object_or_404(User, pk=request.POST.get('id'),
                                           restaurant=restaurant)
                role = request.POST.get('role')
                if role not in ROLE_NAMES or member.pk == request.user.pk:
                    raise ValueError('Rolni o\'zgartirib bo\'lmaydi')
                member.role = role
                member.category = None
                if role == 'kitchen' and request.POST.get('category'):
                    member.category = get_object_or_404(
                        MenuCategory, pk=request.POST['category'], restaurant=restaurant)
                member.save()
                messages.success(request, f'{member.username} roli o\'zgartirildi')
            else:
                role = request.POST.get('role')
                if role not in ROLE_NAMES:
                    raise ValueError('Rolni tanlang')
                category = None
                if request.POST.get('category'):
                    category = get_object_or_404(MenuCategory, pk=request.POST['category'],
                                                 restaurant=restaurant)
                _create_user(request, restaurant, role, category)
                messages.success(request, 'Xodim yaratildi')
        except Exception as e:
            messages.error(request, str(e))
        return redirect('web:staff')
    staff = User.objects.filter(restaurant=restaurant).exclude(pk=request.user.pk) \
        .select_related('category').order_by('id')
    for u in staff:
        u.role_name = ROLE_NAMES.get(u.role, u.role)
    return render(request, 'web/staff.html', {
        'staff': staff, 'roles': ROLE_NAMES,
        'categories': MenuCategory.objects.filter(restaurant=restaurant)})


@role_required('manager')
def manager_menu(request):
    restaurant = request.user.restaurant
    if request.method == 'POST':
        action = request.POST.get('action')
        try:
            if action == 'add_category':
                MenuCategory.objects.create(restaurant=restaurant, name=request.POST['name'].strip())
            elif action == 'delete_category':
                get_object_or_404(MenuCategory, pk=request.POST['id'], restaurant=restaurant).delete()
            elif action == 'add_item':
                category = get_object_or_404(MenuCategory, pk=request.POST['category'],
                                             restaurant=restaurant)
                MenuItem.objects.create(category=category, name=request.POST['name'].strip(),
                                        price=request.POST['price'],
                                        description=request.POST.get('description', ''),
                                        photo=_image_or_none(request.FILES.get('photo')))
            else:
                item = get_object_or_404(MenuItem, pk=request.POST['id'],
                                         category__restaurant=restaurant)
                if action == 'delete_item':
                    item.delete()
                elif action == 'toggle_item':
                    item.is_available = not item.is_available
                    item.save(update_fields=['is_available'])
                elif action == 'set_photo':
                    item.photo = _image_or_none(request.FILES.get('photo'), required=True)
                    item.save(update_fields=['photo'])
        except Exception as e:
            messages.error(request, 'Xato: ' + str(e))
        return redirect('web:menu')
    categories = MenuCategory.objects.filter(restaurant=restaurant).prefetch_related('items')
    return render(request, 'web/menu.html', {'categories': categories})


@role_required('manager')
def manager_tables(request):
    restaurant = request.user.restaurant
    if request.method == 'POST':
        action = request.POST.get('action')
        try:
            if action == 'add_floor':
                Floor.objects.create(restaurant=restaurant, name=request.POST['name'].strip(),
                                     order=int(request.POST.get('order') or 0))
            elif action == 'delete_floor':
                get_object_or_404(Floor, pk=request.POST['id'], restaurant=restaurant).delete()
            elif action == 'add_table':
                floor = get_object_or_404(Floor, pk=request.POST['floor'], restaurant=restaurant)
                RestaurantTable.objects.create(
                    floor=floor, table_number=int(request.POST['table_number']),
                    capacity=int(request.POST.get('capacity') or 4))
            elif action == 'delete_table':
                get_object_or_404(RestaurantTable, pk=request.POST['id'],
                                  floor__restaurant=restaurant).delete()
        except Exception as e:
            messages.error(request, 'Xato (zakazi bor stolni o\'chirib bo\'lmaydi): ' + str(e))
        return redirect('web:tables')
    floors = Floor.objects.filter(restaurant=restaurant).prefetch_related('tables')
    return render(request, 'web/tables.html', {'floors': floors})


@role_required('manager')
def manager_orders(request):
    orders = Order.objects.filter(table__floor__restaurant=request.user.restaurant) \
        .select_related('table', 'waiter').prefetch_related('items__menu_item') \
        .order_by('-created_at')[:100]
    return render(request, 'web/orders.html', {'orders': orders})


@role_required('manager')
def manager_stats(request):
    orders = Order.objects.filter(table__floor__restaurant=request.user.restaurant)
    today = timezone.localdate()
    payments = Payment.objects.filter(order__in=orders)
    top = (OrderItem.objects.filter(order__in=orders).values(name=F('menu_item__name'))
           .annotate(qty=Sum('quantity')).order_by('-qty')[:5])
    return render(request, 'web/stats.html', {
        'today_revenue': payments.filter(created_at__date=today).aggregate(s=Sum('amount'))['s'] or 0,
        'total_revenue': payments.aggregate(s=Sum('amount'))['s'] or 0,
        'today_orders': orders.filter(created_at__date=today).count(),
        'active_orders': orders.exclude(status='paid').count(),
        'paid_orders': orders.filter(status='paid').count(),
        'top': top,
    })


# ---------- Oshxona ----------

@role_required('kitchen')
def kitchen(request):
    user = request.user
    orders = Order.objects.filter(table__floor__restaurant=user.restaurant) \
        .exclude(status='paid').select_related('table', 'waiter') \
        .prefetch_related('items__menu_item').order_by('created_at')

    def pending(order):
        return [i for i in order.items.all() if i.status == 'new'
                and (user.category_id is None or i.menu_item.category_id == user.category_id)]

    if request.method == 'POST':
        order = get_object_or_404(orders, pk=request.POST.get('id'))
        OrderItem.objects.filter(id__in=[i.id for i in pending(order)]) \
            .update(status='ready', ready_at=timezone.now())
        return redirect('web:kitchen')
    tickets = [{'order': o, 'items': items} for o in orders if (items := pending(o))]
    return render(request, 'web/kitchen.html', {'tickets': tickets})


# ---------- Ofitsiant ----------

@role_required('waiter', 'manager')
def waiter_tables(request):
    floors = Floor.objects.filter(restaurant=request.user.restaurant).prefetch_related('tables')
    return render(request, 'web/waiter_tables.html', {'floors': floors})


@role_required('waiter', 'manager')
def waiter_table(request, pk):
    restaurant = request.user.restaurant
    table = get_object_or_404(RestaurantTable, pk=pk, floor__restaurant=restaurant)
    order = table.orders.exclude(status='paid').order_by('-created_at').first()
    if request.method == 'POST':
        chosen = []
        for item in MenuItem.objects.filter(category__restaurant=restaurant, is_available=True):
            try:
                qty = int(request.POST.get(f'qty_{item.id}') or 0)
            except ValueError:
                qty = 0
            if qty > 0:
                chosen.append((item, qty))
        if not chosen:
            messages.error(request, 'Hech narsa tanlanmadi')
            return redirect('web:waiter_table', pk=pk)
        with transaction.atomic():
            if order is None:
                order = Order.objects.create(table=table, waiter=request.user)
            for item, qty in chosen:
                OrderItem.objects.create(order=order, menu_item=item, quantity=qty,
                                         price=item.price)
            table.is_available = False
            table.save(update_fields=['is_available'])
        messages.success(request, 'Zakaz oshxonaga yuborildi')
        return redirect('web:waiter_table', pk=pk)
    categories = MenuCategory.objects.filter(restaurant=restaurant) \
        .prefetch_related('items')
    return render(request, 'web/waiter_table.html', {
        'table': table, 'order': order, 'categories': categories})


# ---------- Kassir ----------

@role_required('cashier', 'manager')
def cashier(request):
    orders = Order.objects.filter(table__floor__restaurant=request.user.restaurant) \
        .exclude(status='paid').select_related('table') \
        .prefetch_related('items__menu_item').order_by('created_at')
    if request.method == 'POST':
        order = get_object_or_404(orders, pk=request.POST.get('id'))
        with transaction.atomic():
            Payment.objects.create(order=order, amount=order.total_amount,
                                   method=request.POST.get('method', 'cash'))
            order.status = 'paid'
            order.save(update_fields=['status'])
            order.table.is_available = True
            order.table.save(update_fields=['is_available'])
        messages.success(request, f'Stol {order.table.table_number} to\'lovi qabul qilindi')
        return redirect('web:cashier')
    return render(request, 'web/cashier.html', {'orders': orders})
