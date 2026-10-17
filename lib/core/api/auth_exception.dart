import 'package:flutter/widgets.dart';
import '../l10n/locale_controller.dart';

/// Thrown by [AuthService] on any failure. [key] is an i18n fallback (see
/// `app_strings.dart`); [message] is the backend's own error text, when one
/// was available — preferred over the fallback. Mirrors the web app's
/// `getAuthErrorMessage` (`src/lib/authErrors.ts`).
class AuthException implements Exception {
  const AuthException(this.key, {this.message});

  final String key;
  final String? message;

  String describe(BuildContext context) => message ?? context.tr(key);
}
