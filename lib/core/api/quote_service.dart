import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/quotes/domain/entities/quote_request.dart';
import '../../features/quotes/data/models/create_quote_request_dto.dart';
import '../../features/quotes/data/models/quote_request_model.dart';
import '../../features/quotes/data/models/quotes_response.dart';

/// Default contact details to prefill the "đặt sỉ" (wholesale request quote)
/// form with, from the signed-in account's own profile.
class QuoteContactDefaults {
  const QuoteContactDefaults({this.phone, this.fullName});

  final String? phone;
  final String? fullName;
}

/// Class-based service for wholesale request-quotes. Real backend calls
/// against `/api/v1/request-quotes` (see BE's `CustomerRequestQuoteController`).
class QuoteService {
  QuoteService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  String _backendMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    return e.message ?? e.toString();
  }

  /// Real backend call to `GET /api/v1/users/me`, used only to prefill the
  /// request form's `contactPhone`/`contactName` — the customer can still
  /// edit both before submitting.
  Future<QuoteContactDefaults> getContactDefaults() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
      final data = res.data!['data'] as Map<String, dynamic>;
      return QuoteContactDefaults(phone: data['phone'] as String?, fullName: data['fullName'] as String?);
    } on DioException {
      return const QuoteContactDefaults();
    }
  }

  /// Real backend call to `GET /api/v1/request-quotes/me`.
  Future<QuotesResponse> getAll({QuoteStatus? status, int page = 0, int size = 20}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.requestQuotes}/me',
        queryParameters: {if (status != null) 'status': _statusToApi(status), 'page': page, 'size': size},
      );
      final page0 = res.data!['data'] as Map<String, dynamic>;
      final content = (page0['content'] as List? ?? const [])
          .map((e) => QuoteRequestModel.fromSummaryJson(e as Map<String, dynamic>))
          .toList();
      final data = content.map((m) => m.toEntity()).toList();
      final totalPages = (page0['totalPages'] as num?)?.toInt() ?? 1;
      final currentPage = (page0['number'] as num?)?.toInt() ?? (page0['currentPage'] as num?)?.toInt() ?? 0;
      final totalElements = (page0['totalElements'] as num?)?.toInt() ?? data.length;
      return QuotesResponse(data: data, hasNextPage: currentPage + 1 < totalPages, totalCount: totalElements);
    } on DioException catch (e) {
      throw Exception('Không thể tải yêu cầu báo giá: ${_backendMessage(e)}');
    } catch (e) {
      throw Exception('Không thể tải yêu cầu báo giá: phản hồi từ máy chủ không hợp lệ ($e)');
    }
  }

  /// Real backend call to `GET /api/v1/request-quotes/{id}`.
  Future<QuoteRequest> getById(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.requestQuotes}/$id');
      return QuoteRequestModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
    } on DioException catch (e) {
      throw Exception('Không thể tải yêu cầu báo giá: ${_backendMessage(e)}');
    } catch (e) {
      throw Exception('Không thể tải yêu cầu báo giá: phản hồi từ máy chủ không hợp lệ ($e)');
    }
  }

  /// Real backend call to `POST /api/v1/request-quotes`.
  Future<QuoteRequest> create(CreateQuoteRequestDTO dto) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(ApiConstants.requestQuotes, data: dto.toJson());
      return QuoteRequestModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
    } on DioException catch (e) {
      throw Exception('Không thể tạo yêu cầu báo giá: ${_backendMessage(e)}');
    } catch (e) {
      throw Exception('Không thể tạo yêu cầu báo giá: phản hồi từ máy chủ không hợp lệ ($e)');
    }
  }

  /// Real backend call to `PUT /api/v1/request-quotes/{id}` — the backend
  /// only allows this while the request is still `PENDING`.
  Future<QuoteRequest> update(String id, CreateQuoteRequestDTO dto) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>('${ApiConstants.requestQuotes}/$id', data: dto.toJson());
      return QuoteRequestModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
    } on DioException catch (e) {
      throw Exception('Không thể cập nhật yêu cầu báo giá: ${_backendMessage(e)}');
    } catch (e) {
      throw Exception('Không thể cập nhật yêu cầu báo giá: phản hồi từ máy chủ không hợp lệ ($e)');
    }
  }

  /// Real backend call to `PATCH /api/v1/request-quotes/{id}/cancel` — the
  /// backend only allows this while `PENDING` or `IN_PROGRESS`.
  Future<QuoteRequest> cancel(String id) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>('${ApiConstants.requestQuotes}/$id/cancel');
      return QuoteRequestModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
    } on DioException catch (e) {
      throw Exception('Không thể hủy yêu cầu báo giá: ${_backendMessage(e)}');
    } catch (e) {
      throw Exception('Không thể hủy yêu cầu báo giá: phản hồi từ máy chủ không hợp lệ ($e)');
    }
  }

  String _statusToApi(QuoteStatus status) {
    switch (status) {
      case QuoteStatus.pending:
        return 'PENDING';
      case QuoteStatus.inProgress:
        return 'IN_PROGRESS';
      case QuoteStatus.ordered:
        return 'ORDERED';
      case QuoteStatus.rejected:
        return 'REJECTED';
      case QuoteStatus.cancelled:
        return 'CANCELLED';
    }
  }
}
