import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import '../models/restaurant.dart';
import '../models/order.dart';

class ApiService {
  static const String baseUrl = 'http://172.20.10.2:8000/api';
  static String? _token;

  static Future<String?> getToken() async {
    if (_token != null) return _token;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('auth_token');
    return _token;
  }

  static Future<void> setToken(String token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  static Future<void> clearToken() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
  }

  static Future<Map<String, String>> _getHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Token $token',
    };
  }

  // Auth endpoints
  static Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/users/login/'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await setToken(data['token']);
        return {'success': true, 'user': User.fromJson(data['user']), 'token': data['token']};
      } else {
        String message = 'Login failed';
        try {
          final body = jsonDecode(utf8.decode(response.bodyBytes));
          if (body is Map && body['error'] != null) message = body['error'].toString();
        } catch (_) {}
        return {'success': false, 'error': message};
      }
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<bool> logout() async {
    try {
      final headers = await _getHeaders();
      await http.post(Uri.parse('$baseUrl/users/logout/'), headers: headers);
      await clearToken();
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<User?> getProfile() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/users/profile/'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return User.fromJson(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<User?> createUser(Map<String, dynamic> userData) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/users/'),
      headers: headers,
      body: jsonEncode(userData),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return User.fromJson(jsonDecode(utf8.decode(response.bodyBytes)));
    }
    throw Exception(_extractError(response));
  }

  static String _extractError(http.Response response) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is Map) {
        final msgs = data.entries.map((e) {
          final v = e.value;
          final text = v is List ? v.join(', ') : v.toString();
          return e.key == 'detail' || e.key == 'error' ? text : '${e.key}: $text';
        });
        if (msgs.isNotEmpty) return msgs.join('\n');
      }
    } catch (_) {}
    return 'Server xatosi (${response.statusCode})';
  }

  // Manager endpoints
  static Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final headers = await _getHeaders();
    final uri = Uri.parse('$baseUrl/$path');
    final encoded = body == null ? null : jsonEncode(body);
    late http.Response response;
    switch (method) {
      case 'POST':
        response = await http.post(uri, headers: headers, body: encoded);
        break;
      case 'PATCH':
        response = await http.patch(uri, headers: headers, body: encoded);
        break;
      case 'DELETE':
        response = await http.delete(uri, headers: headers);
        break;
      default:
        response = await http.get(uri, headers: headers);
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.bodyBytes.isEmpty) return null;
      return jsonDecode(utf8.decode(response.bodyBytes));
    }
    throw Exception(_extractError(response));
  }

  static Future<List<User>> getUsers() async {
    final data = await _send('GET', 'users/') as List;
    return data.map((u) => User.fromJson(u)).toList();
  }

  static Future<void> deleteUser(int id) => _send('DELETE', 'users/$id/');

  static Future<void> updateUserRole(int id, String role, int? categoryId) =>
      _send('PATCH', 'users/$id/', {'role': role, 'category': categoryId});

  // Smena
  static Future<Map<String, dynamic>?> getCurrentShift() async {
    final data = await _send('GET', 'restaurants/shifts/current/');
    return data == null ? null : Map<String, dynamic>.from(data);
  }

  static Future<void> openShift(List<int> staff) =>
      _send('POST', 'restaurants/shifts/open/', {'staff': staff});

  static Future<void> setShiftStaff(List<int> staff) =>
      _send('POST', 'restaurants/shifts/set_staff/', {'staff': staff});

  static Future<void> closeShift() => _send('POST', 'restaurants/shifts/close/');

  // Oshxona (shashlikchi va h.k.)
  static Future<List<Map<String, dynamic>>> getKitchenTickets() async {
    final data = await _send('GET', 'orders/orders/kitchen/') as List;
    return data.map((t) => Map<String, dynamic>.from(t)).toList();
  }

  static Future<void> markTicketReady(int orderId) =>
      _send('POST', 'orders/orders/$orderId/mark_ready/');

  // Dastur egasi
  static Future<List<Map<String, dynamic>>> getRestaurants() async {
    final data = await _send('GET', 'restaurants/restaurants/') as List;
    return data.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  static Future<void> createRestaurant(String name, String monthlyFee) =>
      _send('POST', 'restaurants/restaurants/', {'name': name, 'monthly_fee': monthlyFee});

  static Future<void> setRestaurantActive(int id, bool value) =>
      _send('PATCH', 'restaurants/restaurants/$id/', {'is_active': value});

  static Future<void> deleteRestaurant(int id) => _send('DELETE', 'restaurants/restaurants/$id/');

  static Future<void> payRestaurant(int id, String amount, int months) =>
      _send('POST', 'restaurants/restaurants/$id/pay/', {'amount': amount, 'months': months});

  static Future<List<Map<String, dynamic>>> getRestaurantPayments(int id) async {
    final data = await _send('GET', 'restaurants/restaurants/$id/payments/') as List;
    return data.map((p) => Map<String, dynamic>.from(p)).toList();
  }

  static Future<List<Floor>> getFloorsOrThrow() async {
    final data = await _send('GET', 'restaurants/floors/') as List;
    return data.map((f) => Floor.fromJson(f)).toList();
  }

  static Future<void> createFloor(String name, int order) =>
      _send('POST', 'restaurants/floors/', {'name': name, 'order': order});

  static Future<void> deleteFloor(int id) => _send('DELETE', 'restaurants/floors/$id/');

  static Future<void> createTable(int floorId, int number, int capacity) => _send(
      'POST', 'restaurants/tables/',
      {'floor': floorId, 'table_number': number, 'capacity': capacity});

  static Future<void> deleteTable(int id) => _send('DELETE', 'restaurants/tables/$id/');

  static Future<List<MenuCategory>> getMenuOrThrow() async {
    final data = await _send('GET', 'restaurants/menu-categories/') as List;
    return data.map((c) => MenuCategory.fromJson(c)).toList();
  }

  static Future<void> createMenuCategory(String name) =>
      _send('POST', 'restaurants/menu-categories/', {'name': name});

  static Future<void> deleteMenuCategory(int id) =>
      _send('DELETE', 'restaurants/menu-categories/$id/');

  static Future<void> createMenuItem(int categoryId, String name, String price, String description) =>
      _send('POST', 'restaurants/menu-items/', {
        'category': categoryId,
        'name': name,
        'price': price,
        'description': description,
      });

  static Future<void> deleteMenuItem(int id) => _send('DELETE', 'restaurants/menu-items/$id/');

  static Future<void> setMenuItemAvailable(int id, bool value) =>
      _send('PATCH', 'restaurants/menu-items/$id/', {'is_available': value});

  static Future<List<Order>> getAllOrders() async {
    final data = await _send('GET', 'orders/orders/') as List;
    return data.map((o) => Order.fromJson(o)).toList();
  }

  static Future<Map<String, dynamic>> getStats() async {
    return Map<String, dynamic>.from(await _send('GET', 'orders/orders/stats/'));
  }

  // Restaurant endpoints
  static Future<List<Floor>> getFloors() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/restaurants/floors/'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        return data.map((floor) => Floor.fromJson(floor)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<List<RestaurantTable>> getTablesByFloor(int floorId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/restaurants/tables/?floor=$floorId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        return data.map((table) => RestaurantTable.fromJson(table)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<List<MenuCategory>> getMenuCategories() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/restaurants/menu-categories/'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        return data.map((category) => MenuCategory.fromJson(category)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  // Order endpoints
  static Future<Order?> createOrder(int tableId, List<Map<String, dynamic>> items) async {
    try {
      final headers = await _getHeaders();
      final body = {
        'table': tableId,
        'items': items,
      };
      final response = await http.post(
        Uri.parse('$baseUrl/orders/orders/'),
        headers: headers,
        body: jsonEncode(body),
      );

      if (response.statusCode == 201) {
        return Order.fromJson(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<Order?> getOrder(int orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/orders/orders/$orderId/'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        return Order.fromJson(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<List<Order>> getActiveOrders() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/orders/orders/active_orders/'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        List<dynamic> data = jsonDecode(response.body);
        return data.map((order) => Order.fromJson(order)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  static Future<bool> addOrderItem(int orderId, int menuItemId, int quantity) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/orders/orders/$orderId/add_item/'),
        headers: headers,
        body: jsonEncode({'menu_item_id': menuItemId, 'quantity': quantity}),
      );

      return response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  static Future<bool> completeOrder(int orderId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/orders/orders/$orderId/complete/'),
        headers: headers,
      );

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<Payment?> createPayment(int orderId, double amount, String method) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/orders/payments/'),
        headers: headers,
        body: jsonEncode({'order': orderId, 'amount': amount, 'method': method}),
      );

      if (response.statusCode == 201) {
        return Payment.fromJson(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> markTableAvailable(int tableId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/restaurants/tables/$tableId/mark_available/'),
        headers: headers,
      );

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}
