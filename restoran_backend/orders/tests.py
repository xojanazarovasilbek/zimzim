from django.test import TestCase
from rest_framework.test import APIClient

from users.models import User


class FlowTest(TestCase):
    def test_flow(self):
        User.objects.create_superuser('admin', 'a@a.uz', 'admin12345')
        c = APIClient()
        r = c.post('/api/users/login/', {'username': 'admin', 'password': 'admin12345'}, format='json')
        self.assertEqual(r.status_code, 200, r.content)
        self.assertEqual(r.data['user']['role'], 'manager')
        c.credentials(HTTP_AUTHORIZATION='Token ' + r.data['token'])

        r = c.post('/api/users/', {'username': 'ali', 'password': 'secret1', 'first_name': 'Ali',
                                   'last_name': 'V', 'role': 'waiter'}, format='json')
        self.assertEqual(r.status_code, 201, r.content)

        f = c.post('/api/restaurants/floors/', {'name': '1-qavat'}, format='json').data
        t = c.post('/api/restaurants/tables/', {'floor': f['id'], 'table_number': 1}, format='json').data
        cat = c.post('/api/restaurants/menu-categories/', {'name': 'Ovqat'}, format='json').data
        m = c.post('/api/restaurants/menu-items/', {'category': cat['id'], 'name': 'Osh', 'price': '30000'},
                   format='json').data

        w = APIClient()
        tok = w.post('/api/users/login/', {'username': 'ali', 'password': 'secret1'}, format='json').data['token']
        w.credentials(HTTP_AUTHORIZATION='Token ' + tok)
        self.assertEqual(w.post('/api/users/', {}, format='json').status_code, 403)

        o = w.post('/api/orders/orders/', {'table': t['id'], 'items': [{'menu_item_id': m['id'], 'quantity': 2}]},
                   format='json')
        self.assertEqual(o.status_code, 201, o.content)
        self.assertEqual(o.data['total_amount'], '60000.00')
        self.assertEqual(len(w.get('/api/orders/orders/active_orders/').data), 1)
        self.assertEqual(w.post(f"/api/orders/orders/{o.data['id']}/complete/").status_code, 200)
        p = w.post('/api/orders/payments/', {'order': o.data['id'], 'amount': 60000, 'method': 'cash'},
                   format='json')
        self.assertEqual(p.status_code, 201, p.content)
        self.assertTrue(w.get('/api/restaurants/floors/').data[0]['tables'][0]['is_available'])
