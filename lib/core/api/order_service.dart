import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/orders/domain/entities/expected_points.dart';
import '../../features/orders/domain/entities/order.dart';
import '../../features/orders/domain/entities/order_history.dart';
import '../../features/orders/data/models/create_order_dto.dart';
import '../../features/orders/data/models/order_model.dart';

/// Class-based service for the customer's own orders, calling the real
/// backend (`CustomerOrderController`, `/api/v1/orders` — see
/// `API_REFERENCE.md` section 25). `StaffOrderController` (`/staff/orders`)
/// is out of scope — this app has no staff role.
class OrderService {
  OrderService({Dio? dio}) : _dio = dio ?? DioClient.instance.dio;

  final Dio _dio;

  /// `POST /orders/preview-points` — expected loyalty points for [items] with
  /// an optional [voucherCode]. The backend accepts a null/blank voucher
  /// (ignored) but rejects a wrong one with the same `VOUCHER_*` codes as
  /// `/vouchers/validate`, so a blank code is left out of the body entirely.
  Future<ExpectedPoints> previewPoints({required List<CreateOrderItemDTO> items, String? voucherCode}) async {
    final code = voucherCode?.trim();
    final res = await _dio.post<Map<String, dynamic>>(
      ApiConstants.ordersPreviewPoints,
      data: {'items': items.map((e) => e.toJson()).toList(), if (code != null && code.isNotEmpty) 'voucherCode': code},
    );
    final data = res.data!['data'] as Map<String, dynamic>;
    return ExpectedPoints(
      expectedPoints: (data['expectedPoints'] as num?)?.toInt() ?? 0,
      pointBase: (data['pointBase'] as num?)?.toDouble() ?? 0,
    );
  }

  /// `GET /orders/me` only returns `OrderSummaryResponse` rows (no items/
  /// address) — fetch a single order with [getById] for the detail screen.
  /// One page of `GET /orders/me`, newest first (the backend fixes the order).
  Future<({List<OrderSummaryModel> orders, bool hasMore})> getSummaries({
    OrderStatus? status,
    int page = 0,
    int size = 20,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      ApiConstants.ordersMe,
      queryParameters: {if (status != null) 'status': _statusToJson(status), 'page': page, 'size': size},
    );
    final data = res.data!['data'] as Map<String, dynamic>;
    final content = data['content'] as List;
    return (
      orders: content.map((e) => OrderSummaryModel.fromJson(e as Map<String, dynamic>)).toList(),
      hasMore: page + 1 < ((data['totalPages'] as num?)?.toInt() ?? 1),
    );
  }

  Future<Order> getById(String id) async {
    final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.orders}/$id');
    final data = res.data!['data'] as Map<String, dynamic>;
    return OrderModel.fromJson(data).toEntity();
  }

  /// `GET /orders/{id}/history` — the order's timeline, oldest first, not
  /// paged. (`GET /orders/{id}/tracking` is not used: it only repeats
  /// status/createdAt/deliveredAt from [getById] plus `updatedAt`/
  /// `cancelledAt`, with no carrier tracking data.)
  Future<List<OrderHistoryEntry>> getHistory(String id) async {
    final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.orders}/$id/history');
    final data = res.data!['data'] as List? ?? const [];
    return data.map((e) => OrderHistoryModel.fromJson(e as Map<String, dynamic>)).toList();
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
      case OrderStatus.returned:
        return 'RETURNED';
      case OrderStatus.cancelled:
        return 'CANCELLED';
    }
  }
}
