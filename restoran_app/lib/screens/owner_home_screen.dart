import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../services/auth_provider.dart';
import 'register_screen.dart';

class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({Key? key}) : super(key: key);

  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen> {
  late Future<List<Map<String, dynamic>>> _future = ApiService.getRestaurants();

  void _reload() => setState(() => _future = ApiService.getRestaurants());

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: error ? Colors.red : null),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      _reload();
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<List<String>?> _ask(String title, List<String> labels, {List<String>? initial}) {
    final controllers = [
      for (var i = 0; i < labels.length; i++)
        TextEditingController(text: initial != null ? initial[i] : ''),
    ];
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++)
              TextField(controller: controllers[i], decoration: InputDecoration(labelText: labels[i])),
          ],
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

  Future<void> _addRestaurant() async {
    final v = await _ask('Yangi restoran', ['Nomi', 'Oylik to\'lov (so\'m)']);
    if (v == null || v[0].isEmpty) return;
    try {
      await ApiService.createRestaurant(v[0], v[1].isEmpty ? '0' : v[1]);
      _reload();
      if (!mounted) return;
      final restaurants = await ApiService.getRestaurants();
      final created = restaurants.lastWhere((r) => r['name'] == v[0]);
      if (mounted) _addManager(created['id'] as int);
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _addManager(int restaurantId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RegisterScreen(restaurantId: restaurantId)),
    );
    _reload();
  }

  Future<void> _pay(Map<String, dynamic> r) async {
    final fee = double.tryParse(r['monthly_fee'].toString())?.toStringAsFixed(0) ?? '0';
    final v = await _ask('${r['name']} - to\'lov qabul qilish', ['Summa (so\'m)', 'Necha oy'],
        initial: [fee, '1']);
    if (v == null) return;
    await _run(() => ApiService.payRestaurant(r['id'] as int, v[0], int.tryParse(v[1]) ?? 1));
  }

  Future<void> _history(Map<String, dynamic> r) async {
    try {
      final payments = await ApiService.getRestaurantPayments(r['id'] as int);
      if (!mounted) return;
      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${r['name']} - to\'lovlar'),
          content: SizedBox(
            width: 320,
            child: payments.isEmpty
                ? const Text('To\'lovlar yo\'q')
                : ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in payments)
                        ListTile(
                          dense: true,
                          title: Text('${double.parse(p['amount'].toString()).toStringAsFixed(0)} so\'m - ${p['months']} oy'),
                          subtitle: Text(p['created_at'].toString().substring(0, 10)),
                        ),
                    ],
                  ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Yopish'))],
        ),
      );
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${r['name']} va uning barcha ma\'lumotlari o\'chirilsinmi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Yo\'q')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ha')),
        ],
      ),
    );
    if (ok == true) await _run(() => ApiService.deleteRestaurant(r['id'] as int));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dastur egasi - Restoranlar'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _reload),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await context.read<AuthProvider>().logout();
              if (mounted) Navigator.of(context).pushReplacementNamed('/login');
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addRestaurant,
        icon: const Icon(Icons.add_business),
        label: const Text('Restoran qo\'shish'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Xato: ${snap.error.toString().replaceFirst('Exception: ', '')}'));
          }
          final list = snap.data!;
          if (list.isEmpty) return const Center(child: Text('Hali restoran yo\'q'));
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 90),
            itemCount: list.length,
            itemBuilder: (context, i) => _card(list[i]),
          );
        },
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final ok = r['subscription_ok'] == true;
    final active = r['is_active'] == true;
    final color = ok ? Colors.green : Colors.red;
    final status = !active ? 'To\'xtatilgan' : (ok ? 'Faol' : 'To\'lov muddati tugagan');
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r['name'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                Chip(
                  label: Text(status, style: const TextStyle(color: Colors.white)),
                  backgroundColor: color,
                ),
              ],
            ),
            Text('To\'langan muddat: ${r['paid_until'] ?? '-'}'),
            Text('Oylik: ${double.parse(r['monthly_fee'].toString()).toStringAsFixed(0)} so\'m  |  '
                'Jami to\'langan: ${(r['total_paid'] as num).toStringAsFixed(0)} so\'m'),
            Text('Xodimlar: ${r['staff_count']}'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _pay(r),
                  icon: const Icon(Icons.payments),
                  label: const Text('To\'lov'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addManager(r['id'] as int),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Menejer'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _history(r),
                  icon: const Icon(Icons.history),
                  label: const Text('Tarix'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _run(() => ApiService.setRestaurantActive(r['id'] as int, !active)),
                  icon: Icon(active ? Icons.pause_circle : Icons.play_circle),
                  label: Text(active ? 'To\'xtatish' : 'Yoqish'),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _delete(r),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
