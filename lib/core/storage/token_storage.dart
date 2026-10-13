import 'package:shared_preferences/shared_preferences.dart';

/// Thin `SharedPreferences` wrapper for the JWT access token, read by
/// [AuthInterceptor] and written once a real login call returns a token.
class TokenStorage {
  static const _tokenKey = 'auth_token';

  Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<void> write(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }
}
