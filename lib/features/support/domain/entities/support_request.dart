import '../../../orders/domain/entities/order.dart';

/// Backend `RequestReason`. The refund reasons are picked by the backend, the
/// complaint ones by the customer.
enum SupportRequestReason { cancelledPaid, deliveryReturned, lateDelivery, missingItem, unknown }

/// Backend `RequestStatus`. A completed "missing item" request goes back to
/// [inProgress] when its replacement order gets cancelled.
enum SupportRequestStatus { pending, inProgress, completed, rejected }

/// One missing line of a [SupportRequestReason.missingItem] complaint.
/// [orderItemId] is the order line's id ([OrderItem.id]), not a product id.
class MissingItem {
  const MissingItem({required this.orderItemId, required this.quantity});

  final String orderItemId;
  final int quantity;
}

/// A refund request or complaint the customer sent about one order. It can be
/// neither edited nor withdrawn once sent.
class SupportRequest {
  const SupportRequest({
    required this.id,
    required this.isRefund,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.bankName,
    this.accountNumber,
    this.accountHolder,
    this.refundAmount,
    this.proofImageUrl,
    this.description,
    this.items = const [],
    this.evidenceUrls = const [],
    this.responseText,
    this.replacementOrderId,
    this.isReplacementCancelled = false,
    this.rejectReason,
  });

  final String id;
  final bool isRefund;
  final SupportRequestReason reason;
  final SupportRequestStatus status;
  final DateTime createdAt;

  // Refund
  final String? bankName;
  final String? accountNumber;
  final String? accountHolder;
  final double? refundAmount;

  /// Photo of the bank transfer, once completed.
  final String? proofImageUrl;

  // Complaint
  final String? description;
  final List<MissingItem> items;
  final List<String> evidenceUrls;

  /// The shop's answer to a late-delivery complaint.
  final String? responseText;

  /// The free order sent for the missing items.
  final String? replacementOrderId;

  /// The replacement order was cancelled, so the shop has the request again.
  final bool isReplacementCancelled;

  final String? rejectReason;

  /// Still waiting on the shop.
  bool get isOpen => status == SupportRequestStatus.pending || status == SupportRequestStatus.inProgress;
}

/// How long after it was placed an order not yet handed to the carrier can be
/// reported late. The app's own rule.
const lateBeforeShippingAfter = Duration(hours: 48);

/// Mirrors `SupportRequestServiceImpl.createComplaint`, which answers every
/// violation with the same `INVALID_REQUEST_STATE` — so the app has to not
/// offer what would be refused. (Whether a refund can be asked for depends on
/// the payment, which only the backend knows: `SupportService.canRequestRefund`.)
bool canReportLateDelivery(Order order, List<SupportRequest> requests, {DateTime? now}) {
  final isLate = switch (order.status) {
    OrderStatus.shipping => true,
    // The backend accepts it right away; offering it on an order just placed
    // reads as if something were already wrong.
    OrderStatus.pending || OrderStatus.confirmed || OrderStatus.readyToShip =>
      (now ?? DateTime.now()).difference(order.createdAt) >= lateBeforeShippingAfter,
    _ => false,
  };
  return isLate && !requests.any((r) => r.reason == SupportRequestReason.lateDelivery && r.isOpen);
}

/// One per order unless it was rejected; never for a replacement order.
bool canReportMissingItem(Order order, List<SupportRequest> requests) =>
    order.status == OrderStatus.delivered &&
    !order.isReplacement &&
    !requests.any(
      (r) => r.reason == SupportRequestReason.missingItem && r.status != SupportRequestStatus.rejected,
    );
