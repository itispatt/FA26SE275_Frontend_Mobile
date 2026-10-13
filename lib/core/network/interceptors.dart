import 'package:dio/dio.dart';
import '../storage/token_storage.dart';

/// Attaches the stored JWT to every request and clears it on a 401. No
/// service calls through this yet (all services are mock-backed), so this
/// sits ready and unused until a real backend is wired up.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({TokenStorage? tokenStorage}) : _tokenStorage = tokenStorage ?? TokenStorage();

  final TokenStorage _tokenStorage;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _tokenStorage.read();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode == 401) {
      await _tokenStorage.clear();
      // TODO: notify AuthSession to sign out once a real backend is wired up.
    }
    handler.next(err);
  }
}
