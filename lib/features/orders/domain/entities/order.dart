import 'line_pricing.dart';

enum OrderStatus { awaitingPayment, pending, confirmed, readyToShip, shipping, delivered, returned, cancelled }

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

  /// The order line's own id, which a "missing item" complaint refers to.
  final String id;
  final String productId;
  final String productUnitId;
  final String productName;
  final String unitName;
  final int quantity;
  final double unitPrice;
  final double lineTotal;

  /// Where [lineTotal] comes from, when a discount is behind it.
  final LinePricing? pricing;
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

  /// Voucher applied when the order was created, or null. The amount actually
  /// taken off is [voucherDiscountAmount] — the authoritative figure, unlike
  /// the estimate `/vouchers/validate` returned at checkout.
  final String? voucherCode;
  final double voucherDiscountAmount;

  bool get hasVoucher => voucherCode != null && voucherCode!.isNotEmpty;

  /// Manual discount a staff member set when creating the order on the
  /// customer's behalf (wholesale / "đặt sỉ" flow, `StaffCreateOrderRequest.
  /// discountPercent`). The backend computes `total = productsPrice -
  /// discountAmount - voucherDiscountAmount + shippingFee`, so this line must
  /// be shown for the breakdown to add up.
  final double discountPercent;
  final double discountAmount;

  bool get hasStaffDiscount => discountAmount > 0;

  /// A free order the shop sends for items missing from an earlier one
  /// (`type == REPLACEMENT`), which is [originalOrderId].
  final bool isReplacement;
  final String? originalOrderId;

  /// The backend refuses to let the customer cancel a replacement order.
  bool get canCancel => status.isCancellable && !isReplacement;

  /// A PAYOS order still waiting for the customer to pay — the only state in
  /// which `POST /payments/orders/{id}/payos-link` is accepted, so it is when
  /// "pay again" makes sense.
  bool get canPayAgain => paymentMethod == OrderPaymentMethod.payos && status == OrderStatus.awaitingPayment;

  /// A PAYOS order that has been paid. The status only leaves
  /// `AWAITING_PAYMENT` through the PayOS webhook, so any later status other
  /// than `CANCELLED` means money was taken — and getting it back after
  /// cancelling takes a refund request (see `OrderSupportSection`).
  bool get isPaidOnline =>
      paymentMethod == OrderPaymentMethod.payos && status != OrderStatus.awaitingPayment && status != OrderStatus.cancelled;

  /// Shown once the order is `DELIVERED` and the customer hasn't already
  /// confirmed receipt. The backend rejects any earlier status with
  /// `ORDER_NOT_DELIVERED`, so `SHIPPING` must not offer the button.
  bool get canConfirmReceived => status == OrderStatus.delivered && receivedConfirmedAt == null;
}
