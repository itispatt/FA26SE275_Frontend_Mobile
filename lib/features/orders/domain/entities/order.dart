enum OrderStatus { awaitingPayment, pending, confirmed, readyToShip, shipping, delivered, cancelled }

enum OrderPaymentMethod { cod, payos, bankTransfer }

extension OrderStatusX on OrderStatus {
  /// Mirrors the backend's valid-transition set for `PATCH /orders/{id}/cancel`
  /// (customer-side): only `AWAITING_PAYMENT`/`PENDING`/`CONFIRMED`.
  bool get isCancellable => this == OrderStatus.awaitingPayment || this == OrderStatus.pending || this == OrderStatus.confirmed;
}

/// Never fetched/paginated independently of its parent [Order] — the backend
/// denormalizes `productName`/`unitName` straight onto `OrderItemResponse`
/// rather than nesting a full product, so this stays a bare class with no
/// reference back to the catalog.
class OrderItem {
  const OrderItem({
    required this.productId,
    required this.productUnitId,
    required this.productName,
    required this.unitName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });

  final String productId;
  final String productUnitId;
  final String productName;
  final String unitName;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
}

class Order {
  const Order({
    required this.id,
    required this.code,
    required this.status,
    required this.paymentMethod,
    required this.createdAt,
    required this.items,
    required this.productsPrice,
    required this.shippingFee,
    required this.total,
    this.note = '',
    this.receiverName = '',
    this.receiverPhone = '',
    this.fullAddress = '',
    this.cancelReason,
    this.carrierName,
    this.shippingService,
    this.deliveredAt,
    this.receivedConfirmedAt,
  });

  final String id;
  final String code;
  final OrderStatus status;
  final OrderPaymentMethod paymentMethod;
  final DateTime createdAt;
  final List<OrderItem> items;
  final double productsPrice;
  final double shippingFee;
  final double total;
  final String note;
  final String receiverName;
  final String receiverPhone;
  final String fullAddress;
  final String? cancelReason;
  final String? carrierName;
  final String? shippingService;
  final DateTime? deliveredAt;
  final DateTime? receivedConfirmedAt;

  /// Shown once the carrier has handed the order over (`SHIPPING`/
  /// `DELIVERED`) and the customer hasn't already confirmed receipt.
  bool get canConfirmReceived =>
      (status == OrderStatus.shipping || status == OrderStatus.delivered) && receivedConfirmedAt == null;
}
