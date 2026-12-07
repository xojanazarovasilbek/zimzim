import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class ShiftScreen extends StatefulWidget {
  const ShiftScreen({Key? key}) : super(key: key);

  @override
  State<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<ShiftScreen> {
  static const _roles = {'waiter': 'Ofitsiant', 'cashier': 'Kassir', 'kitchen': 'Oshxona'};

  List<User> _staff = [];
  final Set<int> _selected = {};
  bool _open = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final users = await ApiService.getUsers();
      final shift = await ApiService.getCurrentShift();
      if (!mounted) return;
      setState(() {
        _staff = users.where((u) => _roles.containsKey(u.role)).toList();
        _open = shift != null;
        _selected
          ..clear()
          ..addAll(shift == null ? <int>[] : (shift['staff'] as List).cast<int>());
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      }
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  Future<void> _close() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Smena yopilsinmi? Hamma xodim tizimdan chiqariladi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Yo\'q')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ha')),
        ],
      ),
    );
    if (ok == true) await _run(ApiService.closeShift, 'Smena yopildi');
  }

  @override
  Widget build(BuildContext context) {
    final ids = _selected.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Smena')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Xato: $_error'))
              : Column(
                  children: [
                    Container(
                      width: double.infinity,
                      color: _open ? Colors.green[100] : Colors.red[100],
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _open
                            ? 'Smena ochiq'
                            : 'Smena yopiq - xodimlar kira olmaydi',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: _staff.isEmpty
                          ? const Center(child: Text('Avval xodim yarating'))
                          : ListView(
                              children: [
                                for (final u in _staff)
                                  CheckboxListTile(
                                    value: _selected.contains(u.id),
                                    title: Text(u.firstName.isEmpty ? u.username : '${u.firstName} ${u.lastName}'),
                                    subtitle: Text(_roles[u.role] ?? u.role),
                                    onChanged: (v) => setState(() {
                                      v == true ? _selected.add(u.id) : _selected.remove(u.id);
                                    }),
                                  ),
                              ],
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          if (_open) ...[
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _run(() => ApiService.setShiftStaff(ids), 'Saqlandi'),
                                child: const Text('Saqlash'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red, foregroundColor: Colors.white),
                                onPressed: _close,
                                child: const Text('Smenani yopish'),
                              ),
                            ),
                          ] else
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green, foregroundColor: Colors.white),
                                onPressed: () => _run(() => ApiService.openShift(ids), 'Smena ochildi'),
                                child: const Text('Smenani ochish'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
