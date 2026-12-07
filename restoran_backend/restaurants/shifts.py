from django.db import transaction
from django.utils import timezone
from rest_framework.authtoken.models import Token

from users.authentication import SHIFT_ROLES
from users.models import User

from .models import Shift


def _staff(restaurant, ids):
    return User.objects.filter(restaurant=restaurant, role__in=SHIFT_ROLES, pk__in=ids)


@transaction.atomic
def open_shift(restaurant, manager, staff_ids):
    if restaurant.active_shift():
        raise ValueError('Smena allaqachon ochiq')
    shift = Shift.objects.create(restaurant=restaurant, opened_by=manager)
    shift.staff.set(_staff(restaurant, staff_ids))
    return shift


@transaction.atomic
def set_shift_staff(shift, staff_ids):
    """Smenadan chiqarilgan xodimlar darhol tizimdan chiqariladi."""
    new = set(_staff(shift.restaurant, staff_ids).values_list('pk', flat=True))
    removed = set(shift.staff.values_list('pk', flat=True)) - new
    shift.staff.set(new)
    Token.objects.filter(user_id__in=removed).delete()


@transaction.atomic
def close_shift(shift):
    Token.objects.filter(user__in=shift.staff.all()).delete()
    shift.closed_at = timezone.now()
    shift.save(update_fields=['closed_at'])
