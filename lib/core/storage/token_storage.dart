import 'package:shared_preferences/shared_preferences.dart';

/// Holds the JWT access token in memory only, read by [AuthInterceptor] and
/// written after login/refresh. Per the BE auth guide the access token is not
/// persisted: on launch [AuthSession.restore] gets a fresh one from the
/// persisted `refresh_token` cookie via `/api/v1/auth/refresh`.
class TokenStorage {
  /// Key older builds used to persist the token in SharedPreferences.
  static const _legacyTokenKey = 'auth_token';

  static String? _token;

  Future<String?> read() async => _token;

  Future<void> write(String token) async => _token = token;

  Future<void> clear() async => _token = null;

  /// Removes a token persisted by an older build, so it never lingers on disk.
  static Future<void> purgeLegacyToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyTokenKey);
    } catch (_) {}
  }
}
