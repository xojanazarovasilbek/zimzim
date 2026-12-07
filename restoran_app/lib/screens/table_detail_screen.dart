import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../models/restaurant.dart';
import '../models/order.dart';

class TableDetailScreen extends StatefulWidget {
  final int tableId;

  const TableDetailScreen({Key? key, required this.tableId}) : super(key: key);

  @override
  State<TableDetailScreen> createState() => _TableDetailScreenState();
}

class _TableDetailScreenState extends State<TableDetailScreen> {
  late Future<List<MenuCategory>> _menuFuture;
  Order? _currentOrder;
  final _quantityMap = <int, int>{};

  @override
  void initState() {
    super.initState();
    _menuFuture = ApiService.getMenuCategories();
  }

  void _addItemToOrder(MenuItem item) {
    setState(() {
      if (_quantityMap.containsKey(item.id)) {
        _quantityMap[item.id] = _quantityMap[item.id]! + 1;
      } else {
        _quantityMap[item.id] = 1;
      }
    });
  }

  Future<void> _createOrder() async {
    if (_quantityMap.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ovqat tanlang')),
      );
      return;
    }

    final items = _quantityMap.entries
        .map((e) => {'menu_item_id': e.key, 'quantity': e.value})
        .toList();

    final order = await ApiService.createOrder(widget.tableId, items);
    if (order != null) {
      setState(() {
        _currentOrder = order;
        _quantityMap.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Zakaz qabul qilindi')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Stol #${widget.tableId} - Zakasi Olish'),
      ),
      body: Row(
        children: [
          // Menu
          Expanded(
            flex: 2,
            child: FutureBuilder<List<MenuCategory>>(
              future: _menuFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Xato: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('Menyu topilmadi'));
                }

                final categories = snapshot.data!;
                return ListView.builder(
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final category = categories[index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Text(
                            category.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        ...category.items.map((item) {
                          return ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 56,
                                height: 56,
                                child: (item.image != null && item.image!.isNotEmpty)
                                    ? Image.network(
                                        item.image!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.restaurant_menu),
                                      )
                                    : const Icon(Icons.restaurant_menu),
                              ),
                            ),
                            title: Text(item.name),
                            subtitle: Text('${item.price} so\'m'),
                            enabled: item.isAvailable,
                            onTap: item.isAvailable
                                ? () => _addItemToOrder(item)
                                : null,
                            trailing: const Icon(Icons.add),
                          );
                        }).toList(),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          // Order Items
          Expanded(
            flex: 1,
            child: Container(
              color: Colors.grey[200],
              child: Column(
                children: [
                  Container(
                    color: Theme.of(context).primaryColor,
                    child: const Padding(
                      padding: EdgeInsets.all(12.0),
                      child: Text(
                        'Buyurtma',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _quantityMap.isEmpty
                        ? const Center(
                            child: Text('Ovqat tanlanmagan'),
                          )
                        : ListView.builder(
                            itemCount: _quantityMap.length,
                            itemBuilder: (context, index) {
                              final itemId = _quantityMap.keys.toList()[index];
                              final quantity = _quantityMap[itemId]!;
                              return Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text('ID: $itemId'),
                                    ),
                                    Text('x$quantity'),
                                    IconButton(
                                      icon: const Icon(Icons.delete),
                                      onPressed: () {
                                        setState(() {
                                          _quantityMap.remove(itemId);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _createOrder,
                        child: const Text('Zakas Yuborish'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
