import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import '../constants/api_constants.dart';
import '../storage/secure_cookie_storage.dart';
import 'interceptors.dart';

/// Singleton Dio instance every feature service is constructed with (`final
/// _dio = DioClient.instance.dio;`). Carries two interceptors:
/// - [CookieManager], so the backend's HttpOnly `refresh_token` cookie
///   (set by `/api/v1/auth/login` and `/api/v1/auth/refresh`) survives across
///   requests the way a browser's cookie jar does for the web app. After
///   [init] the jar is a [PersistCookieJar] backed by [SecureCookieStorage]
///   (iOS Keychain / Android Keystore), so
///   the 30-day refresh session survives an app restart and
///   [AuthSession.restore] can sign the user back in on launch.
/// - [AuthInterceptor], for bearer-token injection and refresh-on-401.
class DioClient {
  factory DioClient() => instance;

  DioClient._internal() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    );
    cookieJar = _persistentJar ?? CookieJar();
    dio.interceptors.add(CookieManager(cookieJar));
    dio.interceptors.add(AuthInterceptor(dio: dio, cookieJar: cookieJar));
  }

  static CookieJar? _persistentJar;

  /// Call once in `main()` before anything touches [instance]. Falls back to
  /// an in-memory jar (session lost on restart) if secure storage is
  /// unavailable, e.g. in widget tests.
  static Future<void> init() async {
    try {
      final jar = PersistCookieJar(storage: SecureCookieStorage());
      // Force the storage's init now so a keystore failure lands in this
      // catch instead of on the first request.
      await jar.loadForRequest(Uri.parse(ApiConstants.baseUrl));
      _persistentJar = jar;
    } catch (_) {
      _persistentJar = null;
    }
  }

  static final DioClient instance = DioClient._internal();

  late final Dio dio;
  late final CookieJar cookieJar;
}
