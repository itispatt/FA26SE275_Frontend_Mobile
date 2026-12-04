/// Mirrors the backend's `RequestQuoteStatus` enum (see BE's
/// `CustomerRequestQuoteController` / `RequestQuoteStatus`).
enum QuoteStatus { pending, inProgress, ordered, rejected, cancelled }

extension QuoteStatusLabel on QuoteStatus {
  String get label {
    switch (this) {
      case QuoteStatus.pending:
        return 'Đang chờ';
      case QuoteStatus.inProgress:
        return 'Đang xử lý';
      case QuoteStatus.ordered:
        return 'Đã lên đơn';
      case QuoteStatus.rejected:
        return 'Đã từ chối';
      case QuoteStatus.cancelled:
        return 'Đã hủy';
    }
  }

  /// Mirrors `RequestQuoteStatus.isEditableByCustomer`/`isCancellableByCustomer`.
  bool get isEditable => this == QuoteStatus.pending;

  bool get isCancellable => this == QuoteStatus.pending || this == QuoteStatus.inProgress;
}

/// One line item of a [QuoteRequest] — a `productUnitId` plus the quantity
/// requested at that unit. [productName]/[sku]/[unitName] only come back on
/// the backend's detail response (`RequestQuoteItemResponse`), not when
/// building a request to send.
class QuoteItem {
  const QuoteItem({
    required this.productUnitId,
    required this.quantity,
    this.productId = '',
    this.productName = '',
    this.sku = '',
    this.unitName = '',
  });

  final String productUnitId;
  final int quantity;
  final String productId;
  final String productName;
  final String sku;
  final String unitName;
}

/// Mirrors the backend's `RequestQuoteResponse` (detail) /
/// `RequestQuoteSummaryResponse` (list row — [items] is empty, use
/// [itemCount] instead).
class QuoteRequest {
  const QuoteRequest({
    required this.id,
    required this.contactPhone,
    required this.status,
    required this.createdAt,
    required this.itemCount,
    this.contactName,
    this.content,
    this.rejectReason,
    this.resultNote,
    this.handledByName,
    this.handledAt,
    this.orderId,
    this.orderCode,
    this.items = const [],
  });

  final String id;
  final String contactPhone;
  final String? contactName;
  final String? content;
  final QuoteStatus status;
  final String? rejectReason;
  final String? resultNote;

  /// Staff member who claimed (or rejected) the request — `handledBy.fullName`.
  final String? handledByName;

  /// When it was claimed; only on the detail response.
  final DateTime? handledAt;

  /// Order staff created for this request (`POST /staff/orders` with
  /// `requestQuoteId`). Detail response only; null for requests marked
  /// ORDERED without a linked order, for older ones, and again after the
  /// linked order is cancelled (the request then returns to IN_PROGRESS).
  final String? orderId;
  final String? orderCode;
  final DateTime createdAt;
  final int itemCount;
  final List<QuoteItem> items;
}
