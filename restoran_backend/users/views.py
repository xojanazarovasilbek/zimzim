from django.contrib.auth import authenticate
from rest_framework import exceptions, permissions, status, viewsets
from rest_framework.authtoken.models import Token
from rest_framework.decorators import action
from rest_framework.response import Response

from .authentication import check_subscription
from .models import User
from .serializers import UserSerializer


class IsOwnerOrManager(permissions.BasePermission):
    def has_permission(self, request, view):
        return bool(request.user.is_authenticated
                    and request.user.role in ('owner', 'manager'))


class UserViewSet(viewsets.ModelViewSet):
    serializer_class = UserSerializer

    def get_queryset(self):
        user = self.request.user
        qs = User.objects.select_related('restaurant', 'category').order_by('id')
        if user.role == 'owner':
            return qs.exclude(role='owner')
        return qs.filter(restaurant=user.restaurant).exclude(pk=user.pk)

    def get_permissions(self):
        if self.action == 'login':
            return [permissions.AllowAny()]
        if self.action in ('logout', 'profile'):
            return [permissions.IsAuthenticated()]
        return [IsOwnerOrManager()]

    @action(detail=False, methods=['post'])
    def login(self, request):
        user = authenticate(
            username=request.data.get('username'),
            password=request.data.get('password'),
        )
        if not user:
            return Response({'error': 'Login yoki parol noto\'g\'ri'},
                            status=status.HTTP_400_BAD_REQUEST)
        try:
            check_subscription(user)
        except exceptions.AuthenticationFailed as e:
            return Response({'error': str(e.detail)}, status=status.HTTP_403_FORBIDDEN)
        token, _ = Token.objects.get_or_create(user=user)
        return Response({'token': token.key, 'user': UserSerializer(user).data})

    @action(detail=False, methods=['post'])
    def logout(self, request):
        Token.objects.filter(user=request.user).delete()
        return Response({'success': True})

    @action(detail=False, methods=['get'])
    def profile(self, request):
        return Response(UserSerializer(request.user).data)
