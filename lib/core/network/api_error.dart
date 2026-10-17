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
