import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../services/auth_provider.dart';

class KitchenHomeScreen extends StatefulWidget {
  const KitchenHomeScreen({Key? key}) : super(key: key);

  @override
  State<KitchenHomeScreen> createState() => _KitchenHomeScreenState();
}

class _KitchenHomeScreenState extends State<KitchenHomeScreen> {
  List<Map<String, dynamic>> _tickets = [];
  String? _error;
  bool _loaded = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final tickets = await ApiService.getKitchenTickets();
      if (mounted) {
        setState(() {
          _tickets = tickets;
          _error = null;
          _loaded = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loaded = true;
        });
      }
    }
  }

  Future<void> _ready(int orderId) async {
    try {
      await ApiService.markTicketReady(orderId);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red),
        );
      }
    }
  }

  String _time(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final station = user?.categoryName ?? 'Barcha taomlar';
    return Scaffold(
      appBar: AppBar(
        title: Text('Oshxona - $station'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await context.read<AuthProvider>().logout();
              if (mounted) Navigator.of(context).pushReplacementNamed('/login');
            },
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _tickets.isEmpty
              ? Center(child: Text('Xato: $_error'))
              : _tickets.isEmpty
                  ? const Center(child: Text('Yangi zakaz yo\'q', style: TextStyle(fontSize: 18)))
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 360,
                        mainAxisExtent: 320,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                      ),
                      itemCount: _tickets.length,
                      itemBuilder: (context, i) => _ticket(_tickets[i]),
                    ),
    );
  }

  Widget _ticket(Map<String, dynamic> t) {
    final items = (t['items'] as List).cast<Map<String, dynamic>>();
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Stol ${t['table']}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                Text('#${t['id']}  ${_time(t['created_at'])}'),
              ],
            ),
            if ((t['waiter'] as String).isNotEmpty)
              Text('Ofitsiant: ${t['waiter']}', style: const TextStyle(color: Colors.grey)),
            const Divider(),
            Expanded(
              child: ListView(
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(item['name'], style: const TextStyle(fontSize: 18))),
                          Text('x${item['quantity']}',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                onPressed: () => _ready(t['id'] as int),
                icon: const Icon(Icons.check),
                label: const Text('Tayyor'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
