import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athletitrack/models/user.dart';
import 'package:athletitrack/services/api_service.dart';

class AuthService {
  final ApiService _api = ApiService();

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
  }) async {
    _api.initialize();
    return await _api.register(
      fullName: fullName,
      email: email,
      password: password,
      role: role,
    );
  }

  Future<Map<String, dynamic>> verifyOTP({
    required String email,
    required String otp,
    required String registrationToken,
  }) async {
    return await _api.verifyOTP(
      email: email,
      otp: otp,
      registrationToken: registrationToken,
    );
  }

  Future<Map<String, dynamic>> resendOTP({
    required String email,
    required String registrationToken,
  }) async {
    return await _api.resendOTP(
      email: email,
      registrationToken: registrationToken,
    );
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    _api.initialize();
    return await _api.login(email: email, password: password);
  }

  Future<void> logout() async {
    try {
      await _api.logout();
    } catch (e) {
      // Ignore API errors on logout
    }
    await clearLocalAuth();
  }

  Future<User?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userJson = prefs.getString('current_user');
    if (userJson != null) {
      return User.fromJson(jsonDecode(userJson));
    }
    return null;
  }

  Future<void> saveCurrentUser(User user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('current_user', jsonEncode(user.toJson()));
  }

  Future<void> clearLocalAuth() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('current_user');
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token') != null;
  }

  Future<void> initialize() async {
    _api.initialize();
    await _api.loadToken();
  }
}
