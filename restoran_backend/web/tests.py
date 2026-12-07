import tempfile

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import Client, TestCase, override_settings

from orders.models import Order
from restaurants.models import Restaurant
from users.models import User


def login(username, password):
    c = Client()
    assert c.post('/login/', {'username': username, 'password': password}).status_code == 302
    return c


class WebFlowTest(TestCase):
    def test_full_flow(self):
        User.objects.create_superuser('owner', 'o@o.uz', 'owner12345')
        owner = login('owner', 'owner12345')
        owner.post('/owner/', {'action': 'add', 'name': 'Bir', 'monthly_fee': '100000'})
        r = Restaurant.objects.get()
        owner.post('/owner/', {'action': 'add_manager', 'id': r.id, 'username': 'mgr',
                               'password': 'secret1'})
        mgr = login('mgr', 'secret1')
        self.assertEqual(mgr.get('/owner/').status_code, 302)

        mgr.post('/manager/menu/', {'action': 'add_category', 'name': 'Shashlik'})
        cat = r.categories.get()
        mgr.post('/manager/menu/', {'action': 'add_item', 'category': cat.id, 'name': 'Kabob',
                                    'price': '20000'})
        mgr.post('/manager/tables/', {'action': 'add_floor', 'name': '1'})
        mgr.post('/manager/tables/', {'action': 'add_table', 'floor': r.floors.get().id,
                                      'table_number': 1})
        for username, role, category in [('wtr', 'waiter', ''), ('csh', 'cashier', ''),
                                         ('kit', 'kitchen', cat.id)]:
            mgr.post('/manager/staff/', {'username': username, 'password': 'secret1',
                                         'role': role, 'category': category})
        self.assertEqual(User.objects.filter(restaurant=r).count(), 4)
        self.assertEqual(Client().post('/login/', {'username': 'wtr', 'password': 'secret1'}).status_code, 200)
        ids = [str(u.id) for u in User.objects.filter(restaurant=r).exclude(role='manager')]
        mgr.post('/manager/shift/', {'action': 'open', 'staff': ids})
        self.assertEqual(r.shifts.get().staff.count(), 3)
        for page in ('staff', 'menu', 'tables', 'orders', 'stats'):
            self.assertEqual(mgr.get(f'/manager/{page}/').status_code, 200)

        with tempfile.TemporaryDirectory() as media, override_settings(MEDIA_ROOT=media):
            png = SimpleUploadedFile('a.png', b'\x89PNG\r\n', content_type='image/png')
            mgr.post('/manager/menu/', {'action': 'set_photo', 'id': cat.items.get().id,
                                        'photo': png})
            self.assertTrue(cat.items.get().photo.name.startswith('menu/'))
            self.assertContains(mgr.get('/manager/menu/'), '/media/menu/')
            txt = SimpleUploadedFile('a.txt', b'x', content_type='text/plain')
            mgr.post('/manager/menu/', {'action': 'set_photo', 'id': cat.items.get().id,
                                        'photo': txt})
            self.assertTrue(cat.items.get().photo.name.endswith('.png'))

        waiter_user = User.objects.get(username='wtr')
        mgr.post('/manager/staff/', {'action': 'set_role', 'id': waiter_user.id,
                                     'role': 'kitchen', 'category': cat.id})
        waiter_user.refresh_from_db()
        self.assertEqual((waiter_user.role, waiter_user.category_id), ('kitchen', cat.id))
        mgr.post('/manager/staff/', {'action': 'set_role', 'id': waiter_user.id, 'role': 'waiter'})
        waiter_user.refresh_from_db()
        self.assertEqual((waiter_user.role, waiter_user.category_id), ('waiter', None))

        table = r.floors.get().tables.get()
        item = cat.items.get()
        w = login('wtr', 'secret1')
        self.assertEqual(w.get('/waiter/').status_code, 200)
        w.post(f'/waiter/table/{table.id}/', {f'qty_{item.id}': '2'})
        order = Order.objects.get()
        self.assertEqual(w.get(f'/waiter/table/{table.id}/').status_code, 200)

        k = login('kit', 'secret1')
        self.assertContains(k.get('/kitchen/'), 'Kabob')
        k.post('/kitchen/', {'id': order.id})
        self.assertNotContains(k.get('/kitchen/'), 'Kabob')

        c = login('csh', 'secret1')
        self.assertContains(c.get('/cashier/'), '40000')
        c.post('/cashier/', {'id': order.id, 'method': 'cash'})
        order.refresh_from_db()
        self.assertEqual(order.status, 'paid')
        self.assertEqual(w.get('/cashier/').status_code, 302)

        owner.post('/owner/', {'action': 'toggle', 'id': r.id})
        self.assertEqual(mgr.get('/manager/staff/').status_code, 302)
        self.assertEqual(Client().post('/login/', {'username': 'mgr', 'password': 'secret1'}).status_code, 200)
