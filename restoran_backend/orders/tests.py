from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from users.models import User


def client_for(username, password):
    c = APIClient()
    r = c.post('/api/users/login/', {'username': username, 'password': password}, format='json')
    assert r.status_code == 200, r.content
    c.credentials(HTTP_AUTHORIZATION='Token ' + r.data['token'])
    return c


class FlowTest(TestCase):
    def setUp(self):
        User.objects.create_superuser('owner', 'o@o.uz', 'owner12345')
        self.owner = client_for('owner', 'owner12345')

    def make_restaurant(self, name, manager):
        r = self.owner.post('/api/restaurants/restaurants/',
                            {'name': name, 'monthly_fee': '100000'}, format='json')
        self.assertEqual(r.status_code, 201, r.content)
        m = self.owner.post('/api/users/', {'username': manager, 'password': 'secret1',
                                            'role': 'manager', 'restaurant': r.data['id']},
                            format='json')
        self.assertEqual(m.status_code, 201, m.content)
        return r.data['id'], client_for(manager, 'secret1')

    def test_kitchen_ticket_and_tenant_isolation(self):
        rid, mgr = self.make_restaurant('Bir', 'mgr1')
        _, other = self.make_restaurant('Ikki', 'mgr2')
        self.assertEqual(self.owner.get('/api/users/').data[0]['restaurant_name'], 'Bir')

        f = mgr.post('/api/restaurants/floors/', {'name': '1'}, format='json').data
        t = mgr.post('/api/restaurants/tables/', {'floor': f['id'], 'table_number': 1},
                     format='json').data
        shashlik = mgr.post('/api/restaurants/menu-categories/', {'name': 'Shashlik'},
                            format='json').data
        ichimlik = mgr.post('/api/restaurants/menu-categories/', {'name': 'Ichimlik'},
                            format='json').data
        sh = mgr.post('/api/restaurants/menu-items/', {'category': shashlik['id'],
                      'name': 'Kabob', 'price': '20000'}, format='json').data
        cola = mgr.post('/api/restaurants/menu-items/', {'category': ichimlik['id'],
                        'name': 'Cola', 'price': '8000'}, format='json').data

        for username, role, cat in [('w', 'waiter', None), ('k', 'kitchen', shashlik['id'])]:
            r = mgr.post('/api/users/', {'username': username, 'password': 'secret1',
                                         'role': role, 'category': cat}, format='json')
            self.assertEqual(r.status_code, 201, r.content)
            self.assertEqual(r.data['restaurant'], rid)
        waiter_id = User.objects.get(username='w').id
        r = mgr.post('/api/restaurants/shifts/open/', {'staff': [waiter_id]}, format='json')
        self.assertEqual(r.status_code, 201, r.content)
        self.assertEqual(APIClient().post('/api/users/login/', {'username': 'k', 'password': 'secret1'},
                                          format='json').status_code, 403)
        shift_staff = [waiter_id, User.objects.get(username='k').id]
        mgr.post('/api/restaurants/shifts/set_staff/', {'staff': shift_staff}, format='json')
        waiter, kitchen = client_for('w', 'secret1'), client_for('k', 'secret1')

        o = waiter.post('/api/orders/orders/', {'table': t['id'], 'items': [
            {'menu_item_id': sh['id'], 'quantity': 3}, {'menu_item_id': cola['id']}]},
            format='json')
        self.assertEqual(o.status_code, 201, o.content)

        tickets = kitchen.get('/api/orders/orders/kitchen/').data
        self.assertEqual(len(tickets), 1)
        self.assertEqual([i['name'] for i in tickets[0]['items']], ['Kabob'])
        self.assertEqual(kitchen.get('/api/orders/orders/').status_code, 403)

        self.assertEqual(kitchen.post(f"/api/orders/orders/{o.data['id']}/mark_ready/").status_code, 200)
        self.assertEqual(kitchen.get('/api/orders/orders/kitchen/').data, [])
        items = waiter.get(f"/api/orders/orders/{o.data['id']}/").data['items']
        self.assertEqual({i['menu_item']['name']: i['status'] for i in items},
                         {'Kabob': 'ready', 'Cola': 'new'})

        self.assertEqual(other.get('/api/orders/orders/').data, [])
        self.assertEqual(other.get('/api/restaurants/floors/').data, [])
        self.assertEqual(other.post('/api/restaurants/tables/', {'floor': f['id'], 'table_number': 9},
                                    format='json').status_code, 400)

        self.assertEqual(mgr.post('/api/restaurants/shifts/close/').status_code, 200)
        self.assertEqual(waiter.get('/api/orders/orders/active_orders/').status_code, 401)
        self.assertEqual(mgr.get('/api/restaurants/floors/').status_code, 200)

    def test_subscription_block_and_payment(self):
        rid, mgr = self.make_restaurant('Bir', 'mgr1')
        self.assertEqual(mgr.get('/api/restaurants/floors/').status_code, 200)

        self.owner.patch(f'/api/restaurants/restaurants/{rid}/', {'is_active': False}, format='json')
        self.assertEqual(mgr.get('/api/restaurants/floors/').status_code, 401)
        r = APIClient().post('/api/users/login/', {'username': 'mgr1', 'password': 'secret1'},
                             format='json')
        self.assertEqual(r.status_code, 403)

        self.owner.patch(f'/api/restaurants/restaurants/{rid}/', {'is_active': True}, format='json')
        from restaurants.models import Restaurant
        Restaurant.objects.filter(pk=rid).update(paid_until=timezone.localdate() - timedelta(days=1))
        self.assertEqual(mgr.get('/api/restaurants/floors/').status_code, 401)

        p = self.owner.post(f'/api/restaurants/restaurants/{rid}/pay/', {'amount': '100000'},
                            format='json')
        self.assertEqual(p.status_code, 200, p.content)
        self.assertTrue(p.data['subscription_ok'])
        self.assertEqual(p.data['total_paid'], 100000.0)
        self.assertEqual(mgr.get('/api/restaurants/floors/').status_code, 200)
        self.assertEqual(mgr.get('/api/restaurants/restaurants/').status_code, 403)
