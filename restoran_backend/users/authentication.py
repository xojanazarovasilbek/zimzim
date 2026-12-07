from rest_framework import exceptions
from rest_framework.authentication import TokenAuthentication

SHIFT_ROLES = ('waiter', 'cashier', 'kitchen')


def access_block_reason(user):
    """Foydalanuvchi tizimda ishlay olmasa sababini qaytaradi (obuna va smena tekshiruvi)."""
    if user.role == 'owner':
        return None
    restaurant = user.restaurant
    if restaurant is None:
        return 'Foydalanuvchi hech qaysi restoranga biriktirilmagan.'
    reason = restaurant.block_reason()
    if reason:
        return reason
    if user.role in SHIFT_ROLES:
        shift = restaurant.active_shift()
        if shift is None or not shift.staff.filter(pk=user.pk).exists():
            return 'Smena ochilmagan yoki siz smenaga biriktirilmagansiz. Menejerga murojaat qiling.'
    return None


def check_subscription(user):
    reason = access_block_reason(user)
    if reason:
        raise exceptions.AuthenticationFailed(reason)


class SubscriptionTokenAuthentication(TokenAuthentication):
    def authenticate_credentials(self, key):
        user, token = super().authenticate_credentials(key)
        check_subscription(user)
        return user, token
