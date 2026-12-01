import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../storage/token_storage.dart';
import 'auth_events.dart';

/// Marks a request as part of the auth flow itself (refresh/logout), so
/// [AuthInterceptor] never tries to refresh-and-retry it — that would either
/// recurse (refresh calling refresh) or mask a real login/logout failure as
/// a session expiry. Mirrors the web app's `X-Auth-Request` header.
const isAuthRequestKey = 'isAuthRequest';

/// Public, pre-authentication endpoints — e.g. a 401 from login means "wrong
/// password", not "your session expired". These must never trigger a silent
/// refresh attempt, or that unrelated refresh failure (no valid session
/// exists yet) overwrites the real error shown to the user.
const _publicAuthPaths = [
  ApiConstants.login,
  ApiConstants.register,
  ApiConstants.verifyEmail,
  ApiConstants.resendVerification,
  ApiConstants.forgotPassword,
  ApiConstants.verifyPasswordResetCode,
  ApiConstants.resetPassword,
];

/// Attaches the stored access token to every request; on a 401 from any
/// other endpoint, attempts one silent refresh (via the `refresh_token`
/// cookie — see [DioClient]'s `CookieManager`) and retries the request once.
/// Concurrent 401s share a single in-flight refresh call. Mirrors the web
/// app's axios response interceptor in `src/services/api.ts`.
class AuthInterceptor extends Interceptor {
  // ignore: prefer_initializing_formals — the public param name `dio` differs
  // from the private field `_dio`, which an initializing formal can't do.
  AuthInterceptor({required Dio dio, CookieJar? cookieJar, TokenStorage? tokenStorage})
    : _dio = dio,
      _cookieJar = cookieJar,
      _tokenStorage = tokenStorage ?? TokenStorage();

  final Dio _dio;
  final CookieJar? _cookieJar;
  final TokenStorage _tokenStorage;
  Future<String>? _refreshFuture;

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    // Never send the bearer token to /api/v1/auth/*: the backend ignores it
    // there, and a stale token has no business on login/register calls.
    final isAuthEndpoint = options.path.contains(ApiConstants.authBase);
    final token = isAuthEndpoint ? null : await _tokenStorage.read();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final isAuthRequest = options.extra[isAuthRequestKey] == true;
    final isPublicAuthPath = _publicAuthPaths.any((path) => options.path.contains(path));

    if (err.response?.statusCode != 401 || isAuthRequest || isPublicAuthPath) {
      if (isAuthRequest && err.response?.statusCode == 401) {
        await _forceLogout();
      }
      return handler.next(err);
    }

    if (options.extra['retried'] == true) {
      // Already retried once with a fresh token and still unauthorized —
      // the session is dead, not just the access token.
      await _forceLogout();
      return handler.next(err);
    }

    final String accessToken;
    try {
      accessToken = await _refreshAccessToken();
    } catch (refreshError) {
      // Only a real answer from the backend (401 INVALID_REFRESH_TOKEN,
      // 403 ACCOUNT_DISABLED, ...) means the session is dead. A network
      // failure/timeout on /refresh says nothing about the session, so keep
      // the user signed in and just fail this request.
      final sessionRejected = refreshError is DioException && refreshError.response != null;
      if (sessionRejected) await _forceLogout(clearCookies: true);
      return handler.next(err);
    }

    final retryOptions = options..extra['retried'] = true;
    retryOptions.headers['Authorization'] = 'Bearer $accessToken';
    try {
      final response = await _dio.fetch<dynamic>(retryOptions);
      return handler.resolve(response);
    } on DioException catch (retryError) {
      // The retry has already been through this interceptor (a second 401
      // forced logout there via the `retried` flag), so just surface it.
      return handler.next(retryError);
    }
  }

  Future<String> _refreshAccessToken() {
    return _refreshFuture ??= _performRefresh().whenComplete(() => _refreshFuture = null);
  }

  Future<String> _performRefresh() async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiConstants.refresh,
      options: Options(extra: {isAuthRequestKey: true}, headers: {'X-Auth-Request': '1'}),
    );
    final data = response.data!['data'] as Map<String, dynamic>;
    final accessToken = data['accessToken'] as String;
    await _tokenStorage.write(accessToken);
    return accessToken;
  }

  /// [clearCookies] drops the refresh cookie once the backend has rejected
  /// it, so the next launch doesn't retry a dead session.
  Future<void> _forceLogout({bool clearCookies = false}) async {
    await _tokenStorage.clear();
    if (clearCookies) await _cookieJar?.deleteAll();
    AuthEvents.instance.emitForcedLogout();
  }
}
