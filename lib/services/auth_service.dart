import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService with ChangeNotifier {
  static const _isLoggedInKey = 'isLoggedIn';
  static const _roleKey = 'role';

  Future<void> login(String username, String password) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    if (username == 'cr@app.com' && password == '123456') {
      await prefs.setBool(_isLoggedInKey, true);
      await prefs.setString(_roleKey, 'cr');
      notifyListeners();
    } else if (username == 'teacher@app.com' && password == '123456') {
      await prefs.setBool(_isLoggedInKey, true);
      await prefs.setString(_roleKey, 'teacher');
      notifyListeners();
    } else {
      throw Exception('Invalid credentials');
    }
  }

  Future<void> logout() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_isLoggedInKey);
    await prefs.remove(_roleKey);
    notifyListeners(); // This is the critical line
  }

  Future<bool> isLoggedIn() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isLoggedInKey) ?? false;
  }

  Future<String?> getRole() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(_roleKey);
  }
}
