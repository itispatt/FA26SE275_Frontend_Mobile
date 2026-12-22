import 'package:dio/dio.dart';

/// Pulls the backend's `message` field out of a failed response, mirroring
/// the web app's `getAuthErrorMessage` (`src/lib/authErrors.ts`). Falls back
/// to [fallback] (or null) when the error isn't a Dio response error, or the
/// body has no usable `message`.
String? backendErrorMessage(Object error, {String? fallback}) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      final message = data['message'] as String;
      if (message.isNotEmpty) return message;
    }
  }
  return fallback;
}

/// Pulls the backend's stable `code` (the `AppException` enum name, e.g.
/// `VOUCHER_EXPIRED`) out of a failed response. Null when the error isn't a
/// Dio response error or the body has no `code` — DTO-validation failures
/// (`@NotBlank`, `@Size`…) only carry a `message`, never a `code`.
String? backendErrorCode(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['code'] is String) {
      final code = data['code'] as String;
      if (code.isNotEmpty) return code;
    }
  }
  return null;
}

/// The backend's `data` object of a failed response (ids, names, quantities
/// that go with `code`). Empty when there is none.
Map<String, dynamic> backendErrorData(Object error) {
  if (error is DioException) {
    final body = error.response?.data;
    if (body is Map && body['data'] is Map) {
      return Map<String, dynamic>.from(body['data'] as Map);
    }
  }
  return const {};
}
