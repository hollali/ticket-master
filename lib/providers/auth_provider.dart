import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _service = AuthService();
  bool loading = false;
  String? error;

  AuthService get service => _service;

  void clearError() {
    if (error == null) return;
    error = null;
    notifyListeners();
  }

  String _friendly(Object e) {
    if (e is AuthException) return e.message;
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring('Exception: '.length) : s;
  }

  Future<bool> register(String name, String email, String password) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _service.register(name, email, password);
      return true;
    } catch (e) {
      error = _friendly(e);
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<bool> login(String email, String password) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _service.login(email, password);
      return true;
    } catch (e) {
      error = _friendly(e);
      return false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    await _service.logout();
    notifyListeners();
  }
}
