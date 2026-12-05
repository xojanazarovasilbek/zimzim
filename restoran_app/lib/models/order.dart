import 'restaurant.dart';

class OrderItem {
  final int id;
  final MenuItem menuItem;
  final int quantity;
  final double price;

  OrderItem({
    required this.id,
    required this.menuItem,
    required this.quantity,
    required this.price,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'],
      menuItem: MenuItem.fromJson(json['menu_item']),
      quantity: json['quantity'],
      price: double.parse(json['price'].toString()),
    );
  }
}

class Order {
  final int id;
  final RestaurantTable table;
  final String status;
  final double totalAmount;
  final List<OrderItem> items;
  final DateTime createdAt;

  Order({
    required this.id,
    required this.table,
    required this.status,
    required this.totalAmount,
    required this.items,
    required this.createdAt,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    var itemsList = (json['items'] as List?)
        ?.map((item) => OrderItem.fromJson(item))
        .toList() ?? [];
    return Order(
      id: json['id'],
      table: RestaurantTable.fromJson(json['table'] is Map ? json['table'] : {'id': json['table'], 'table_number': 0, 'capacity': 4, 'is_available': true, 'floor': 0}),
      status: json['status'],
      totalAmount: double.parse(json['total_amount'].toString()),
      items: itemsList,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class Payment {
  final int id;
  final int orderId;
  final double amount;
  final String method;
  final DateTime createdAt;

  Payment({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.method,
    required this.createdAt,
  });

  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      id: json['id'],
      orderId: json['order'],
      amount: double.parse(json['amount'].toString()),
      method: json['method'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}
