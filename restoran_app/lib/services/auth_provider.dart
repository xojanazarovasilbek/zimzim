import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  User? _user;
  String? _token;
  bool _isLoading = false;
  String? _error;

  User? get user => _user;
  String? get token => _token;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _token != null && _user != null;

  Future<bool> login(String username, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await ApiService.login(username, password);
      if (result['success']) {
        _user = result['user'];
        _token = result['token'];
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _error = result['error'] ?? 'Login failed';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await ApiService.logout();
    _user = null;
    _token = null;
    _error = null;
    notifyListeners();
  }

  Future<bool> initializeAuth() async {
    final token = await ApiService.getToken();
    if (token != null) {
      _token = token;
      final user = await ApiService.getProfile();
      if (user != null) {
        _user = user;
        notifyListeners();
        return true;
      }
    }
    return false;
  }

  Future<bool> createUser(Map<String, dynamic> userData) async {
    _isLoading = true;
    notifyListeners();

    try {
      final user = await ApiService.createUser(userData);
      _isLoading = false;
      notifyListeners();
      return user != null;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
