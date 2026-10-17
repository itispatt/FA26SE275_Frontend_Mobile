import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import '../constants/api_constants.dart';
import 'interceptors.dart';

/// Singleton Dio instance every feature service is constructed with (`final
/// _dio = DioClient.instance.dio;`). Carries two interceptors:
/// - [CookieManager], so the backend's HttpOnly `refresh_token` cookie
///   (set by `/api/v1/auth/login` and `/api/v1/auth/refresh`) survives
///   across requests the same way a browser's cookie jar does for the web
///   app. In-memory only — a fresh app launch starts a new cookie jar, so
///   a user who force-quits the app loses their refresh session and must
///   log in again. Swap in a `PersistCookieJar` (same `cookie_jar` package,
///   backed by a file directory via `path_provider`) if that needs fixing.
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
    dio.interceptors.add(CookieManager(CookieJar()));
    dio.interceptors.add(AuthInterceptor(dio: dio));
  }

  static final DioClient instance = DioClient._internal();

  late final Dio dio;
}
