import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'interceptors.dart';

/// Singleton Dio instance every feature service is constructed with (`final
/// _dio = DioClient.instance.dio;`), ready for when a real backend exists.
class DioClient {
  DioClient._internal()
    : dio = Dio(
        BaseOptions(
          baseUrl: ApiConstants.baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
        ),
      ) {
    dio.interceptors.add(AuthInterceptor());
  }

  static final DioClient instance = DioClient._internal();

  final Dio dio;
}
