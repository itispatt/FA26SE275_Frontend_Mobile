import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/payments/domain/entities/payos_link.dart';

/// PayOS payment links for the customer's own orders (`PaymentController`,
/// `/api/v1/payments`). Only valid for an order created with `PAYOS` that is
/// still `AWAITING_PAYMENT`; otherwise the backend answers with a
/// `PAYMENT_*` / `ORDER_*` code (see `apiErrorMessage`).
class PaymentService {
  PaymentService({Dio? dio}) : _dio = dio ?? DioClient.instance.dio;

  final Dio _dio;

  /// `POST /payments/orders/{orderId}/payos-link`. The backend returns the
  /// existing link while it is still valid, or a fresh one once it expired,
  /// so this is safe to call again for "pay again".
  Future<PayosLink> createPayosLink(String orderId) async {
    final res = await _dio.post<Map<String, dynamic>>(ApiConstants.paymentsPayosLink(orderId));
    final data = res.data!['data'] as Map<String, dynamic>;
    return PayosLink(paymentId: data['paymentId'] as String? ?? '', checkoutUrl: data['checkoutUrl'] as String?);
  }
}
