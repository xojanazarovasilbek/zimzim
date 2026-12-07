from rest_framework.routers import DefaultRouter

from . import views

router = DefaultRouter()
router.register('restaurants', views.RestaurantViewSet, basename='restaurant')
router.register('shifts', views.ShiftViewSet, basename='shift')
router.register('floors', views.FloorViewSet, basename='floor')
router.register('tables', views.TableViewSet, basename='table')
router.register('menu-categories', views.MenuCategoryViewSet, basename='menu-category')
router.register('menu-items', views.MenuItemViewSet, basename='menu-item')

urlpatterns = router.urls
