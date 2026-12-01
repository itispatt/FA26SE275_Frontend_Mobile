import '../../domain/entities/order.dart';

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

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      productId: json['productId'] as String? ?? '',
      productUnitId: json['productUnitId'] as String? ?? '',
      productName: json['productName'] as String? ?? '',
      unitName: json['unitName'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: (json['unitPrice'] as num?)?.toDouble() ?? 0,
      lineTotal: (json['lineTotal'] as num?)?.toDouble() ?? 0,
    );
  }

  OrderItem toEntity() => OrderItem(
    productId: productId,
    productUnitId: productUnitId,
    productName: productName,
    unitName: unitName,
    quantity: quantity,
    unitPrice: unitPrice,
    lineTotal: lineTotal,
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
  });

  final String id;
  final String code;
  final OrderStatus status;
  final double total;
  final DateTime createdAt;

  factory OrderSummaryModel.fromJson(Map<String, dynamic> json) {
    return OrderSummaryModel(
      id: json['id'] as String? ?? '',
      code: json['code'] as String? ?? '',
      status: _statusFromJson(json['status'] as String?),
      total: (json['total'] as num?)?.toDouble() ?? 0,
      createdAt: json['createdAt'] == null ? DateTime.now() : DateTime.parse(json['createdAt'] as String),
    );
  }
}
