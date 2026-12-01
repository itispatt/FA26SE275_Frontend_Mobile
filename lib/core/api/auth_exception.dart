import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import '../l10n/locale_controller.dart';
import '../network/api_error.dart';

/// Backend `code` values from `/api/v1/auth/*` mapped to i18n keys, so the
/// user sees a translated message instead of the backend's English text.
const _codeKeys = {
  'EMAIL_ALREADY_EXISTS': 'errors.emailExists',
  'INVALID_VERIFICATION_CODE': 'errors.otpInvalid',
  'VERIFICATION_EMAIL_DELIVERY_FAILED': 'errors.emailDeliveryFailed',
  'INVALID_CREDENTIALS': 'errors.invalidCredentials',
  'EMAIL_NOT_VERIFIED': 'errors.emailNotVerified',
  'ACCOUNT_DISABLED': 'errors.accountDisabled',
  'INVALID_PASSWORD_RESET_CODE': 'errors.otpInvalid',
  'RATE_LIMIT_EXCEEDED': 'errors.rateLimited',
};

/// Thrown by [AuthService] on any failure. [key] is the i18n key shown to the
/// user; [message] is only set for backend validation errors (HTTP 400 with no
/// `code`), which have no stable code to translate from. [code] is the
/// backend's error code, for screens that branch on it (e.g. navigate to email
/// verification on `EMAIL_NOT_VERIFIED`). [retryAfter] comes from the
/// `Retry-After` header on an IP-level 429.
class AuthException implements Exception {
  const AuthException(this.key, {this.message, this.code, this.retryAfter});

  factory AuthException.fromError(Object error, String fallbackKey) {
    if (error is AuthException) return error;
    if (error is! DioException) return AuthException(fallbackKey);

    final response = error.response;
    if (response == null) return const AuthException('errors.network');

    final code = backendErrorCode(error);
    final retrySeconds = int.tryParse(response.headers.value('retry-after') ?? '');
    final retryAfter = retrySeconds != null && retrySeconds > 0 ? Duration(seconds: retrySeconds) : null;

    if (response.statusCode == 429) {
      return AuthException('errors.rateLimited', code: code ?? 'RATE_LIMIT_EXCEEDED', retryAfter: retryAfter);
    }
    final mappedKey = _codeKeys[code];
    if (mappedKey != null) return AuthException(mappedKey, code: code);
    if (response.statusCode == 400 && code == null) {
      return AuthException(fallbackKey, message: backendErrorMessage(error));
    }
    return AuthException(fallbackKey, code: code);
  }

  final String key;
  final String? message;
  final String? code;
  final Duration? retryAfter;

  bool get isRateLimited => code == 'RATE_LIMIT_EXCEEDED';

  String describe(BuildContext context) => message ?? context.tr(key);
}
