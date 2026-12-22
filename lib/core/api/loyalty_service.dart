import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/api_error_messages.dart';
import '../network/dio_client.dart';
import '../../features/loyalty/domain/entities/loyalty.dart';
import '../../features/loyalty/data/models/loyalty_model.dart';
import '../../features/loyalty/data/models/loyalty_transactions_response.dart';

/// Class-based service for the signed-in customer's loyalty points — backed
/// by the real `CustomerLoyaltyController` (`/api/v1/customers/me/loyalty`).
class LoyaltyService {
  LoyaltyService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  /// Real backend call to `GET /api/v1/customers/me/loyalty`.
  Future<LoyaltyBalance> getBalance() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiConstants.customersMeLoyalty);
      return LoyaltyBalanceModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không thể tải số dư điểm thưởng', e));
    }
  }

  /// Real backend call to `GET /api/v1/customers/me/loyalty/transactions`.
  Future<LoyaltyTransactionsResponse> getTransactions({int page = 0, int size = 20}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.customersMeLoyaltyTransactions,
        queryParameters: {'page': page, 'size': size},
      );
      final page0 = res.data!['data'] as Map<String, dynamic>;
      final data = (page0['content'] as List? ?? const [])
          .map((e) => LoyaltyTransactionModel.fromJson(e as Map<String, dynamic>).toEntity())
          .toList();
      final totalPages = (page0['totalPages'] as num?)?.toInt() ?? 1;
      final number = (page0['number'] as num?)?.toInt() ?? page;
      final totalElements = (page0['totalElements'] as num?)?.toInt() ?? data.length;
      return LoyaltyTransactionsResponse(data: data, hasNextPage: number + 1 < totalPages, totalCount: totalElements);
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không thể tải lịch sử điểm thưởng', e));
    }
  }
}
