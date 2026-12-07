import 'package:flutter/material.dart';
import '../models/order.dart';
import '../models/restaurant.dart';
import '../models/user.dart';
import '../services/api_service.dart';
import 'register_screen.dart';

String _clean(Object e) => e.toString().replaceFirst('Exception: ', '');

void _toast(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(msg), backgroundColor: error ? Colors.red : null),
  );
}

Future<List<String>?> _askFields(
  BuildContext context,
  String title,
  List<String> labels, {
  List<TextInputType>? types,
}) {
  final controllers = labels.map((_) => TextEditingController()).toList();
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++)
              TextField(
                controller: controllers[i],
                keyboardType: types?[i],
                decoration: InputDecoration(labelText: labels[i]),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Bekor')),
        ElevatedButton(
          onPressed: () => Navigator.pop(ctx, controllers.map((c) => c.text.trim()).toList()),
          child: const Text('Saqlash'),
        ),
      ],
    ),
  );
}

Future<bool> _confirm(BuildContext context, String text) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Yo\'q')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ha')),
      ],
    ),
  );
  return ok ?? false;
}

class _AsyncBody<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;

  const _AsyncBody({required this.future, required this.builder, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Xato: ${_clean(snapshot.error!)}', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: onRetry, child: const Text('Qayta urinish')),
                ],
              ),
            ),
          );
        }
        return builder(snapshot.data as T);
      },
    );
  }
}

class UsersScreen extends StatefulWidget {
  const UsersScreen({Key? key}) : super(key: key);

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  late Future<List<User>> _future = ApiService.getUsers();

  void _reload() => setState(() => _future = ApiService.getUsers());

  static const _roles = {
    'manager': 'Menejer',
    'waiter': 'Ofitsiant',
    'cashier': 'Kassir',
    'kitchen': 'Oshxona',
  };

  Future<void> _changeRole(User u) async {
    var role = u.role;
    int? categoryId = u.categoryId;
    final categories = await ApiService.getMenuOrThrow().catchError((_) => <MenuCategory>[]);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('${u.username} - rolni o\'zgartirish'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: _roles.containsKey(role) ? role : 'waiter',
                items: [
                  for (final e in _roles.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) => setLocal(() => role = v ?? role),
              ),
              if (role == 'kitchen')
                DropdownButtonFormField<int?>(
                  value: categoryId,
                  decoration: const InputDecoration(labelText: 'Kategoriya'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Hammasi')),
                    for (final c in categories)
                      DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setLocal(() => categoryId = v),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Bekor')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Saqlash')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ApiService.updateUserRole(u.id, role, role == 'kitchen' ? categoryId : null);
      _reload();
    } catch (e) {
      if (mounted) _toast(context, _clean(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Foydalanuvchilar')),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen()));
          _reload();
        },
        child: const Icon(Icons.person_add),
      ),
      body: _AsyncBody<List<User>>(
        future: _future,
        onRetry: _reload,
        builder: (users) => ListView.builder(
          itemCount: users.length,
          itemBuilder: (context, i) {
            final u = users[i];
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(u.username),
              onTap: () => _changeRole(u),
              subtitle: Text('${u.firstName} ${u.lastName} - ${_roles[u.role] ?? u.role}'
                  '${u.categoryName != null ? ' (${u.categoryName})' : ''}'),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () async {
                  if (!await _confirm(context, '${u.username} o\'chirilsinmi?')) return;
                  try {
                    await ApiService.deleteUser(u.id);
                    _reload();
                  } catch (e) {
                    if (mounted) _toast(context, _clean(e), error: true);
                  }
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class FloorsScreen extends StatefulWidget {
  const FloorsScreen({Key? key}) : super(key: key);

  @override
  State<FloorsScreen> createState() => _FloorsScreenState();
}

class _FloorsScreenState extends State<FloorsScreen> {
  late Future<List<Floor>> _future = ApiService.getFloorsOrThrow();

  void _reload() => setState(() => _future = ApiService.getFloorsOrThrow());

  Future<void> _add() async {
    final v = await _askFields(context, 'Yangi qavat', ['Nomi', 'Tartib raqami'],
        types: [TextInputType.text, TextInputType.number]);
    if (v == null || v[0].isEmpty) return;
    try {
      await ApiService.createFloor(v[0], int.tryParse(v[1]) ?? 0);
      _reload();
    } catch (e) {
      if (mounted) _toast(context, _clean(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Restoran - Qavatlar')),
      floatingActionButton: FloatingActionButton(onPressed: _add, child: const Icon(Icons.add)),
      body: _AsyncBody<List<Floor>>(
        future: _future,
        onRetry: _reload,
        builder: (floors) => floors.isEmpty
            ? const Center(child: Text('Qavat yo\'q. + tugmasini bosing'))
            : ListView.builder(
                itemCount: floors.length,
                itemBuilder: (context, i) => ListTile(
                  leading: const Icon(Icons.layers),
                  title: Text(floors[i].name),
                  subtitle: Text('${floors[i].tables.length} ta stol'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      if (!await _confirm(context, 'Qavat va uning stollari o\'chirilsinmi?')) return;
                      try {
                        await ApiService.deleteFloor(floors[i].id);
                        _reload();
                      } catch (e) {
                        if (mounted) _toast(context, _clean(e), error: true);
                      }
                    },
                  ),
                ),
              ),
      ),
    );
  }
}

class TablesAdminScreen extends StatefulWidget {
  const TablesAdminScreen({Key? key}) : super(key: key);

  @override
  State<TablesAdminScreen> createState() => _TablesAdminScreenState();
}

class _TablesAdminScreenState extends State<TablesAdminScreen> {
  late Future<List<Floor>> _future = ApiService.getFloorsOrThrow();

  void _reload() => setState(() => _future = ApiService.getFloorsOrThrow());

  Future<void> _add(Floor floor) async {
    final v = await _askFields(context, '${floor.name}: yangi stol', ['Stol raqami', 'Sig\'imi'],
        types: [TextInputType.number, TextInputType.number]);
    final number = v == null ? null : int.tryParse(v[0]);
    if (number == null) return;
    try {
      await ApiService.createTable(floor.id, number, int.tryParse(v![1]) ?? 4);
      _reload();
    } catch (e) {
      if (mounted) _toast(context, _clean(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stollar')),
      body: _AsyncBody<List<Floor>>(
        future: _future,
        onRetry: _reload,
        builder: (floors) => floors.isEmpty
            ? const Center(child: Text('Avval "Restoran" bo\'limida qavat qo\'shing'))
            : ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  for (final floor in floors)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(floor.name,
                                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle),
                                  onPressed: () => _add(floor),
                                ),
                              ],
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final t in floor.tables)
                                  InputChip(
                                    avatar: Icon(Icons.table_restaurant,
                                        color: t.isAvailable ? Colors.green : Colors.red),
                                    label: Text('Stol ${t.tableNumber} (${t.capacity})'),
                                    onDeleted: () async {
                                      if (!await _confirm(context, 'Stol o\'chirilsinmi?')) return;
                                      try {
                                        await ApiService.deleteTable(t.id);
                                        _reload();
                                      } catch (e) {
                                        if (mounted) _toast(context, _clean(e), error: true);
                                      }
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class MenuAdminScreen extends StatefulWidget {
  const MenuAdminScreen({Key? key}) : super(key: key);

  @override
  State<MenuAdminScreen> createState() => _MenuAdminScreenState();
}

class _MenuAdminScreenState extends State<MenuAdminScreen> {
  late Future<List<MenuCategory>> _future = ApiService.getMenuOrThrow();

  void _reload() => setState(() => _future = ApiService.getMenuOrThrow());

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      _reload();
    } catch (e) {
      if (mounted) _toast(context, _clean(e), error: true);
    }
  }

  Future<void> _addCategory() async {
    final v = await _askFields(context, 'Yangi kategoriya', ['Nomi']);
    if (v == null || v[0].isEmpty) return;
    await _run(() => ApiService.createMenuCategory(v[0]));
  }

  Future<void> _addItem(MenuCategory c) async {
    final v = await _askFields(context, '${c.name}: yangi taom', ['Nomi', 'Narxi', 'Tavsif'],
        types: [TextInputType.text, TextInputType.number, TextInputType.text]);
    if (v == null || v[0].isEmpty || v[1].isEmpty) return;
    await _run(() => ApiService.createMenuItem(c.id, v[0], v[1], v[2]));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menyu')),
      floatingActionButton: FloatingActionButton(
        onPressed: _addCategory,
        child: const Icon(Icons.create_new_folder),
      ),
      body: _AsyncBody<List<MenuCategory>>(
        future: _future,
        onRetry: _reload,
        builder: (cats) => cats.isEmpty
            ? const Center(child: Text('Kategoriya yo\'q. Pastdagi tugma bilan qo\'shing'))
            : ListView(
                children: [
                  for (final c in cats)
                    ExpansionTile(
                      initiallyExpanded: true,
                      title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.add), onPressed: () => _addItem(c)),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () async {
                              if (!await _confirm(context, 'Kategoriya o\'chirilsinmi?')) return;
                              await _run(() => ApiService.deleteMenuCategory(c.id));
                            },
                          ),
                        ],
                      ),
                      children: [
                        for (final item in c.items)
                          ListTile(
                            title: Text(item.name),
                            subtitle: Text('${item.price.toStringAsFixed(0)} so\'m'),
                            leading: Switch(
                              value: item.isAvailable,
                              onChanged: (v) => _run(() => ApiService.setMenuItemAvailable(item.id, v)),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete),
                              onPressed: () => _run(() => ApiService.deleteMenuItem(item.id)),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
      ),
    );
  }
}

class OrdersAdminScreen extends StatefulWidget {
  const OrdersAdminScreen({Key? key}) : super(key: key);

  @override
  State<OrdersAdminScreen> createState() => _OrdersAdminScreenState();
}

class _OrdersAdminScreenState extends State<OrdersAdminScreen> {
  late Future<List<Order>> _future = ApiService.getAllOrders();

  void _reload() => setState(() => _future = ApiService.getAllOrders());

  static const _statuses = {'pending': 'Kutilmoqda', 'completed': 'Tayyor', 'paid': 'To\'langan'};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Zakazlar'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _reload)],
      ),
      body: _AsyncBody<List<Order>>(
        future: _future,
        onRetry: _reload,
        builder: (orders) => orders.isEmpty
            ? const Center(child: Text('Zakaz yo\'q'))
            : ListView.builder(
                itemCount: orders.length,
                itemBuilder: (context, i) {
                  final o = orders[i];
                  return ExpansionTile(
                    leading: const Icon(Icons.receipt_long),
                    title: Text('Zakaz #${o.id} - Stol ${o.table.tableNumber}'),
                    subtitle: Text(
                        '${_statuses[o.status] ?? o.status} - ${o.totalAmount.toStringAsFixed(0)} so\'m'),
                    children: [
                      for (final it in o.items)
                        ListTile(
                          dense: true,
                          title: Text(it.menuItem.name),
                          trailing: Text('x${it.quantity}'),
                        ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class StatsScreen extends StatefulWidget {
  const StatsScreen({Key? key}) : super(key: key);

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<Map<String, dynamic>> _future = ApiService.getStats();

  void _reload() => setState(() => _future = ApiService.getStats());

  Widget _tile(String title, Object value, IconData icon) => Card(
        child: ListTile(leading: Icon(icon), title: Text(title), trailing: Text('$value',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistika'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _reload)],
      ),
      body: _AsyncBody<Map<String, dynamic>>(
        future: _future,
        onRetry: _reload,
        builder: (s) => ListView(
          padding: const EdgeInsets.all(8),
          children: [
            _tile('Bugungi tushum', '${(s['today_revenue'] as num).toStringAsFixed(0)} so\'m', Icons.today),
            _tile('Umumiy tushum', '${(s['total_revenue'] as num).toStringAsFixed(0)} so\'m', Icons.payments),
            _tile('Bugungi zakazlar', s['today_orders'], Icons.assignment),
            _tile('Faol zakazlar', s['active_orders'], Icons.pending_actions),
            _tile('To\'langan zakazlar', s['paid_orders'], Icons.check_circle),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Eng ko\'p sotilgan', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final t in (s['top_items'] as List))
              ListTile(title: Text('${t['name']}'), trailing: Text('x${t['qty']}')),
          ],
        ),
      ),
    );
  }
}
