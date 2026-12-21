import '../../domain/entities/line_pricing.dart';
import '../../domain/entities/order.dart';
import '../../domain/entities/order_history.dart';

OrderStatus _statusFromJson(String? value) {
  switch (value) {
    case 'AWAITING_PAYMENT':
      return OrderStatus.awaitingPayment;
    case 'PENDING':
      return OrderStatus.pending;
    case 'CONFIRMED':
      return OrderStatus.confirmed;
    case 'READY_TO_SHIP':
      return OrderStatus.readyToShip;
    case 'SHIPPING':
      return OrderStatus.shipping;
    case 'DELIVERED':
      return OrderStatus.delivered;
    case 'RETURNED':
      return OrderStatus.returned;
    case 'CANCELLED':
      return OrderStatus.cancelled;
    default:
      return OrderStatus.pending;
  }
}

OrderPaymentMethod _paymentMethodFromJson(String? value) {
  switch (value) {
    case 'PAYOS':
      return OrderPaymentMethod.payos;
    case 'BANK_TRANSFER':
      return OrderPaymentMethod.bankTransfer;
    default:
      return OrderPaymentMethod.cod;
  }
}

class OrderItemModel {
  const OrderItemModel({
    required this.id,
    required this.productId,
    required this.productUnitId,
    required this.productName,
    required this.unitName,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.pricing,
  });

  final String id;
  final String productId;
  final String productUnitId;
  final String productName;
  final String unitName;
  final int quantity;
  final double unitPrice;
  final double lineTotal;
  final LinePricing? pricing;

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: json['id'] as String? ?? '',
      productId: json['productId'] as String? ?? '',
      productUnitId: json['productUnitId'] as String? ?? '',
      productName: json['productName'] as String? ?? '',
      unitName: json['unitName'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      lineTotal: (json['lineTotal'] as num?)?.toDouble() ?? 0,
      pricing: LinePricing.fromJson(json),
    );
  }

  OrderItem toEntity() => OrderItem(
    id: id,
    productId: productId,
    productUnitId: productUnitId,
    productName: productName,
    unitName: unitName,
    quantity: quantity,
    unitPrice: unitPrice,
    lineTotal: lineTotal,
    pricing: pricing,
  );
}

class OrderModel {
  const OrderModel({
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
    this.voucherCode,
    this.voucherDiscountAmount = 0,
    this.discountPercent = 0,
    this.discountAmount = 0,
    this.isReplacement = false,
    this.originalOrderId,
  });

  final String id;
  final String code;
  final OrderStatus status;
  final OrderPaymentMethod paymentMethod;
  final DateTime createdAt;
  final List<OrderItemModel> items;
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
  final String? voucherCode;
  final double voucherDiscountAmount;
  final double discountPercent;
  final double discountAmount;
  final bool isReplacement;
  final String? originalOrderId;

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    return OrderModel(
      id: json['id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      status: _statusFromJson(json['status'] as String?),
      paymentMethod: _paymentMethodFromJson(json['paymentMethod'] as String?),
      createdAt: json['createdAt'] == null ? DateTime.now() : DateTime.parse(json['createdAt'] as String),
      items: (json['items'] as List? ?? const []).map((e) => OrderItemModel.fromJson(e as Map<String, dynamic>)).toList(),
      productsPrice: (json['productsPrice'] as num?)?.toDouble() ?? 0,
      shippingFee: (json['shippingFee'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      note: json['note'] as String? ?? '',
      receiverName: json['receiverName'] as String? ?? '',
      receiverPhone: json['receiverPhone'] as String? ?? '',
      fullAddress: json['fullAddress'] as String? ?? '',
      cancelReason: json['cancelReason'] as String?,
      carrierName: json['carrierName'] as String?,
      shippingService: json['shippingService'] as String?,
      deliveredAt: json['deliveredAt'] == null ? null : DateTime.parse(json['deliveredAt'] as String),
      receivedConfirmedAt: json['receivedConfirmedAt'] == null ? null : DateTime.parse(json['receivedConfirmedAt'] as String),
      voucherCode: json['voucherCode'] as String?,
      voucherDiscountAmount: (json['voucherDiscountAmount'] as num?)?.toDouble() ?? 0,
      discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0,
      isReplacement: json['type'] == 'REPLACEMENT',
      originalOrderId: json['originalOrderId'] as String?,
    );
  }

  Order toEntity() {
    return Order(
      id: id,
      code: code,
      status: status,
      paymentMethod: paymentMethod,
      createdAt: createdAt,
      items: items.map((e) => e.toEntity()).toList(),
      productsPrice: productsPrice,
      shippingFee: shippingFee,
      total: total,
      note: note,
      receiverName: receiverName,
      receiverPhone: receiverPhone,
      fullAddress: fullAddress,
      cancelReason: cancelReason,
      carrierName: carrierName,
      shippingService: shippingService,
      deliveredAt: deliveredAt,
      receivedConfirmedAt: receivedConfirmedAt,
      voucherCode: voucherCode,
      voucherDiscountAmount: voucherDiscountAmount,
      discountPercent: discountPercent,
      discountAmount: discountAmount,
      isReplacement: isReplacement,
      originalOrderId: originalOrderId,
    );
  }
}

/// Lightweight row for `GET /orders/me` (`OrderSummaryResponse`) — the list
/// screen only ever needs these fields, not the full detail shape above.
class OrderSummaryModel {
  const OrderSummaryModel({
    required this.id,
    required this.code,
    required this.status,
    required this.total,
    required this.createdAt,
    required this.paymentMethod,
    this.receiverName = '',
  });

  final String id;
  final String code;
  final OrderStatus status;
  final double total;
  final DateTime createdAt;
  final OrderPaymentMethod paymentMethod;
  final String receiverName;

  /// See `Order.isReplacement`; a row has no `type`, but any other order has
  /// at least a shipping fee to pay.
  bool get isReplacement => total == 0 && paymentMethod == OrderPaymentMethod.cod;

  factory OrderSummaryModel.fromJson(Map<String, dynamic> json) {
    return OrderSummaryModel(
      paymentMethod: _paymentMethodFromJson(json['paymentMethod'] as String?),
      receiverName: json['receiverName'] as String? ?? '',
      id: json['id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      status: _statusFromJson(json['status'] as String?),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      createdAt: json['createdAt'] == null ? DateTime.now() : DateTime.parse(json['createdAt'] as String),
    );
  }
}

/// `OrderHistoryResponse` — one entry of `GET /orders/{id}/history`.
class OrderHistoryModel {
  static OrderHistoryEntry fromJson(Map<String, dynamic> json) {
    final from = json['fromStatus'] as String?;
    final to = json['toStatus'] as String?;
    final createdAt = json['createdAt'] as String?;
    return OrderHistoryEntry(
      action: _historyActionFromJson(json['action'] as String?),
      actor: _actorFromJson(json['actorType'] as String?),
      // `fromStatus` is null on CREATED; don't let the parser's PENDING
      // fallback invent one.
      fromStatus: from == null ? null : _statusFromJson(from),
      toStatus: to == null ? null : _statusFromJson(to),
      note: json['note'] as String?,
      createdAt: (createdAt == null ? null : DateTime.tryParse(createdAt)) ?? DateTime.now(),
    );
  }

  static OrderHistoryAction _historyActionFromJson(String? value) {
    switch (value) {
      case 'CREATED':
        return OrderHistoryAction.created;
      case 'STATUS_CHANGED':
        return OrderHistoryAction.statusChanged;
      case 'CANCELLED':
        return OrderHistoryAction.cancelled;
      case 'RECEIVED_CONFIRMED':
        return OrderHistoryAction.receivedConfirmed;
      default:
        return OrderHistoryAction.unknown;
    }
  }

  static OrderActor _actorFromJson(String? value) {
    switch (value) {
      case 'CUSTOMER':
        return OrderActor.customer;
      case 'STAFF':
        return OrderActor.staff;
      case 'SYSTEM':
        return OrderActor.system;
      default:
        return OrderActor.unknown;
    }
  }
}
