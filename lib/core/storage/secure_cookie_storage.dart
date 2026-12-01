import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// [Storage] backend for `PersistCookieJar` that keeps cookies — in practice
/// the backend's HttpOnly `refresh_token` — in the platform keystore
/// (iOS Keychain / Android Keystore-backed storage) instead of a plain file.
class SecureCookieStorage implements Storage {
  SecureCookieStorage({FlutterSecureStorage? storage}) : _storage = storage ?? const FlutterSecureStorage();

  static const _prefix = 'cookie_jar.';

  /// SharedPreferences flag marking that this install has run before.
  static const _installedKey = 'secure_cookie_storage.installed';

  final FlutterSecureStorage _storage;

  @override
  Future<void> init(bool persistSession, bool ignoreExpires) async {
    // iOS Keychain entries survive an uninstall, unlike SharedPreferences.
    // On the first launch of a fresh install, drop any leftover cookies so a
    // reinstalled app doesn't silently restore the previous user's session.
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_installedKey) != true) {
      final all = await _storage.readAll();
      for (final key in all.keys.where((k) => k.startsWith(_prefix))) {
        await _storage.delete(key: key);
      }
      await prefs.setBool(_installedKey, true);
    }
  }

  @override
  Future<String?> read(String key) => _storage.read(key: '$_prefix$key');

  @override
  Future<void> write(String key, String value) => _storage.write(key: '$_prefix$key', value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: '$_prefix$key');

  @override
  Future<void> deleteAll(List<String> keys) async {
    for (final key in keys) {
      await delete(key);
    }
  }
}
