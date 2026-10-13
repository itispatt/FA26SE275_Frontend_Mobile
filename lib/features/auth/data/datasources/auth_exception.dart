/// Thrown with an i18n key (see `app_strings.dart`) as [key].
class AuthException implements Exception {
  const AuthException(this.key);
  final String key;
}
