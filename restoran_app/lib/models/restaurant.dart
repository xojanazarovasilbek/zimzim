class MenuItem {
  final int id;
  final String name;
  final String description;
  final double price;
  final String? image;
  final bool isAvailable;

  MenuItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    this.image,
    required this.isAvailable,
  });

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'],
      name: json['name'],
      description: json['description'] ?? '',
      price: double.parse(json['price'].toString()),
      image: json['image'],
      isAvailable: json['is_available'] ?? true,
    );
  }
}

class MenuCategory {
  final int id;
  final String name;
  final List<MenuItem> items;

  MenuCategory({
    required this.id,
    required this.name,
    required this.items,
  });

  factory MenuCategory.fromJson(Map<String, dynamic> json) {
    var itemsList = (json['items'] as List?)
        ?.map((item) => MenuItem.fromJson(item))
        .toList() ?? [];
    return MenuCategory(
      id: json['id'],
      name: json['name'],
      items: itemsList,
    );
  }
}

class Table {
  final int id;
  final int tableNumber;
  final int capacity;
  final bool isAvailable;
  final int floorId;

  Table({
    required this.id,
    required this.tableNumber,
    required this.capacity,
    required this.isAvailable,
    required this.floorId,
  });

  factory Table.fromJson(Map<String, dynamic> json) {
    return Table(
      id: json['id'],
      tableNumber: json['table_number'],
      capacity: json['capacity'] ?? 4,
      isAvailable: json['is_available'] ?? true,
      floorId: json['floor'],
    );
  }
}

class Floor {
  final int id;
  final String name;
  final int order;
  final List<Table> tables;

  Floor({
    required this.id,
    required this.name,
    required this.order,
    required this.tables,
  });

  factory Floor.fromJson(Map<String, dynamic> json) {
    var tablesList = (json['tables'] as List?)
        ?.map((table) => Table.fromJson(table))
        .toList() ?? [];
    return Floor(
      id: json['id'],
      name: json['name'],
      order: json['order'] ?? 0,
      tables: tablesList,
    );
  }
}
