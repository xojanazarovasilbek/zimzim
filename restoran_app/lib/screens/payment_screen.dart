import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/order.dart';

class PaymentScreen extends StatefulWidget {
  final int orderId;

  const PaymentScreen({Key? key, required this.orderId}) : super(key: key);

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late Future<Order?> _orderFuture;
  String _selectedMethod = 'cash';
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _orderFuture = ApiService.getOrder(widget.orderId);
  }

  Future<void> _processPayment(Order order) async {
    setState(() => _isProcessing = true);

    final payment = await ApiService.createPayment(
      order.id,
      order.totalAmount,
      _selectedMethod,
    );

    if (payment != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('To\'lov amalga oshirildi')),
        );
        Navigator.pop(context);
        Navigator.pop(context);
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('To\'lovda xato')),
        );
      }
    }

    setState(() => _isProcessing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('To\'lov Qilish'),
      ),
      body: FutureBuilder<Order?>(
        future: _orderFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('Zakas topilmadi'));
          }

          final order = snapshot.data!;
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Stol #${order.table.tableNumber}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text('Buyurtma tarkibi:'),
                        const SizedBox(height: 8),
                        ...order.items.map((item) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(item.menuItem.name),
                                ),
                                Text('x${item.quantity}'),
                                SizedBox(
                                  width: 80,
                                  child: Text(
                                    '${item.price * item.quantity} so\'m',
                                    textAlign: TextAlign.right,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'JAMI:',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${order.totalAmount} so\'m',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'To\'lov usuli:',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                RadioListTile(
                  title: const Text('Naqd (Pul)'),
                  value: 'cash',
                  groupValue: _selectedMethod,
                  onChanged: (value) {
                    setState(() => _selectedMethod = value ?? 'cash');
                  },
                ),
                RadioListTile(
                  title: const Text('Karta'),
                  value: 'card',
                  groupValue: _selectedMethod,
                  onChanged: (value) {
                    setState(() => _selectedMethod = value ?? 'cash');
                  },
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : () => _processPayment(order),
                    child: _isProcessing
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('To\'lovni Tasdiqlash'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
