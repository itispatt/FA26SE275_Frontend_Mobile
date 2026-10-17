import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/orders/domain/entities/order.dart';
import '../../features/orders/data/models/create_order_dto.dart';
import '../../features/orders/data/models/order_model.dart';

/// Class-based service for the customer's own orders, calling the real
/// backend (`CustomerOrderController`, `/api/v1/orders` — see
/// `API_REFERENCE.md` section 25). `StaffOrderController` (`/staff/orders`)
/// is out of scope — this app has no staff role.
class OrderService {
  OrderService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  /// `GET /orders/me` only returns `OrderSummaryResponse` rows (no items/
  /// address) — fetch a single order with [getById] for the detail screen.
  Future<List<OrderSummaryModel>> getSummaries({OrderStatus? status}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      ApiConstants.ordersMe,
      queryParameters: {if (status != null) 'status': _statusToJson(status), 'size': 50},
    );
    final page = res.data!['data'] as Map<String, dynamic>;
    final content = page['content'] as List;
    return content.map((e) => OrderSummaryModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Order> getById(String id) async {
    final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.orders}/$id');
    final data = res.data!['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data).toEntity();
  }

  Future<Order> create(CreateOrderDTO dto) async {
    final res = await _dio.post<Map<String, dynamic>>(ApiConstants.orders, data: dto.toJson());
    final data = res.data!['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data).toEntity();
  }

  Future<Order> cancel(String id, {String? reason}) async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '${ApiConstants.orders}/$id/cancel',
      data: reason == null ? null : {'reason': reason},
    );
    final data = res.data!['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data).toEntity();
  }

  Future<Order> confirmReceived(String id) async {
    final res = await _dio.patch<Map<String, dynamic>>('${ApiConstants.orders}/$id/confirm-received');
    final data = res.data!['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data).toEntity();
  }

  String _statusToJson(OrderStatus status) {
    switch (status) {
      case OrderStatus.awaitingPayment:
        return 'AWAITING_PAYMENT';
      case OrderStatus.pending:
        return 'PENDING';
      case OrderStatus.confirmed:
        return 'CONFIRMED';
      case OrderStatus.readyToShip:
        return 'READY_TO_SHIP';
      case OrderStatus.shipping:
        return 'SHIPPING';
      case OrderStatus.delivered:
        return 'DELIVERED';
      case OrderStatus.cancelled:
        return 'CANCELLED';
    }
  }
}
