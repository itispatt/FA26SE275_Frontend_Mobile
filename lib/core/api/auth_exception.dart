import 'package:dio/dio.dart';
import '../network/api_error.dart';
import '../network/api_error_messages.dart';

const _rateLimitedMessage = 'Bạn thao tác quá nhiều. Vui lòng thử lại sau.';
const _networkMessage = 'Lỗi kết nối. Vui lòng kiểm tra mạng và thử lại.';

/// Backend DTO validation errors (HTTP 400 without a `code`) only carry an
/// English per-field message, so the user sees this generic one instead.
const _validationMessage = 'Thông tin chưa hợp lệ. Vui lòng kiểm tra lại.';

/// Backend `code` values from `/api/v1/auth/*` mapped to the Vietnamese
/// message shown to the user (the backend's own `message` is English).
const _codeMessages = {
  'EMAIL_ALREADY_EXISTS': 'Đã có tài khoản dùng email này.',
  'INVALID_VERIFICATION_CODE': 'Mã không đúng hoặc đã hết hạn.',
  'VERIFICATION_EMAIL_DELIVERY_FAILED': 'Không gửi được email. Vui lòng thử lại sau.',
  'INVALID_CREDENTIALS': 'Email hoặc mật khẩu không đúng.',
  'EMAIL_NOT_VERIFIED': 'Email của bạn chưa được xác minh.',
  'ACCOUNT_DISABLED': 'Tài khoản đã bị khoá. Vui lòng liên hệ hỗ trợ.',
  'INVALID_PASSWORD_RESET_CODE': 'Mã không đúng hoặc đã hết hạn.',
  'PASSWORD_TOO_LONG': 'Mật khẩu quá dài. Hãy dùng mật khẩu ngắn hơn.',
  'INVALID_REFRESH_TOKEN': 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
  'RATE_LIMIT_EXCEEDED': _rateLimitedMessage,
};

/// Thrown by [AuthService] on any failure. [message] is the Vietnamese text
/// shown to the user. [code] is the backend's error code, for screens that
/// branch on it (e.g. navigate to email verification on
/// `EMAIL_NOT_VERIFIED`). [retryAfter] comes from the `Retry-After` header on
/// an IP-level 429.
class AuthException implements Exception {
  const AuthException(this.message, {this.code, this.retryAfter});

  /// Maps any error from a Dio call: known backend codes get their own
  /// message, network failures a connection message, 400 validation errors a
  /// generic one, and anything else [fallback].
  factory AuthException.fromError(Object error, String fallback) {
    if (error is AuthException) return error;
    if (error is! DioException) return AuthException(fallback);

    final response = error.response;
    if (response == null) return const AuthException(_networkMessage);

    final code = backendErrorCode(error);
    final retrySeconds = int.tryParse(response.headers.value('retry-after') ?? '');
    final retryAfter = retrySeconds != null && retrySeconds > 0 ? Duration(seconds: retrySeconds) : null;

    if (response.statusCode == 429) {
      return AuthException(_rateLimitedMessage, code: code ?? 'RATE_LIMIT_EXCEEDED', retryAfter: retryAfter);
    }
    final mapped = _codeMessages[code];
    if (mapped != null) return AuthException(mapped, code: code);
    if (response.statusCode == 400 && code == null) return const AuthException(_validationMessage);
    logUnmappedApiError(error);
    return AuthException(fallback, code: code);
  }

  final String message;
  final String? code;
  final Duration? retryAfter;

  bool get isRateLimited => code == 'RATE_LIMIT_EXCEEDED';

  @override
  String toString() => 'AuthException($code): $message';
}
