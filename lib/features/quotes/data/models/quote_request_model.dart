import '../../../orders/domain/entities/line_pricing.dart';
import '../../domain/entities/quote_request.dart';

String? _handlerNameFromJson(dynamic value) {
  if (value is Map && value['fullName'] is String) return value['fullName'] as String;
  return null;
}

DateTime _dateFromJson(dynamic value) {
  if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
  return DateTime.now();
}

QuoteStatus _statusFromJson(String? value) {
  switch (value) {
    case 'IN_PROGRESS':
      return QuoteStatus.inProgress;
    case 'ORDERED':
      return QuoteStatus.ordered;
    case 'REJECTED':
      return QuoteStatus.rejected;
    case 'CANCELLED':
      return QuoteStatus.cancelled;
    default:
      return QuoteStatus.pending;
  }
}

QuotePricing? _pricingFromJson(Map<String, dynamic> json) {
  final order = json['orderPricing'] as Map<String, dynamic>?;
  final data = order ?? json['pricingPreview'] as Map<String, dynamic>?;
  if (data == null) return null;
  double? number(String key) => (data[key] as num?)?.toDouble();
  return QuotePricing(
    isFinal: order != null,
    lines: {
      for (final e in (data['items'] as List? ?? const []).cast<Map<String, dynamic>>())
        e['productUnitId'] as String: LinePricing.fromJson(e),
    },
    subtotalBeforeDiscount: number('subtotalBeforeDiscount'),
    discountAmount: number('discountAmount') ?? 0,
    productsTotal: number('productsTotal'),
    shippingFee: number('shippingFee') ?? 0,
    orderDiscountAmount: number('orderDiscountAmount') ?? 0,
    voucherDiscountAmount: number('voucherDiscountAmount') ?? 0,
    total: number('total'),
  );
}

class QuoteItemModel {
  const QuoteItemModel({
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

  factory QuoteItemModel.fromJson(Map<String, dynamic> json) {
    return QuoteItemModel(
      productUnitId: json['productUnitId'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      productId: json['productId'] as String? ?? '',
      productName: json['productName'] as String? ?? '',
      sku: json['sku'] as String? ?? '',
      unitName: json['unitName'] as String? ?? '',
    );
  }

  QuoteItem toEntity() => QuoteItem(
    productUnitId: productUnitId,
    quantity: quantity,
    productId: productId,
    productName: productName,
    sku: sku,
    unitName: unitName,
  );
}

/// Data-layer model for both `RequestQuoteResponse` (detail, via [fromJson])
/// and `RequestQuoteSummaryResponse` (list row, via [fromSummaryJson] — no
/// `items`, only `itemCount`).
class QuoteRequestModel {
  const QuoteRequestModel({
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
    this.pricing,
  });

  final String id;
  final String contactPhone;
  final String? contactName;
  final String? content;
  final QuoteStatus status;
  final String? rejectReason;
  final String? resultNote;
  final String? handledByName;
  final DateTime? handledAt;
  final String? orderId;
  final String? orderCode;
  final DateTime createdAt;
  final int itemCount;
  final List<QuoteItemModel> items;
  final QuotePricing? pricing;

  factory QuoteRequestModel.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List? ?? const [])
        .map((e) => QuoteItemModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return QuoteRequestModel(
      id: json['id'] as String? ?? '',
      contactPhone: json['contactPhone'] as String? ?? '',
      contactName: json['contactName'] as String?,
      content: json['content'] as String?,
      status: _statusFromJson(json['status'] as String?),
      rejectReason: json['rejectReason'] as String?,
      resultNote: json['resultNote'] as String?,
      handledByName: _handlerNameFromJson(json['handledBy']),
      handledAt: json['handledAt'] is String ? DateTime.tryParse(json['handledAt'] as String) : null,
      orderId: json['orderId'] as String?,
      orderCode: json['orderCode'] as String?,
      createdAt: _dateFromJson(json['createdAt']),
      itemCount: items.length,
      items: items,
      pricing: _pricingFromJson(json),
    );
  }

  factory QuoteRequestModel.fromSummaryJson(Map<String, dynamic> json) {
    return QuoteRequestModel(
      id: json['id'] as String? ?? '',
      contactPhone: json['contactPhone'] as String? ?? '',
      contactName: json['contactName'] as String?,
      status: _statusFromJson(json['status'] as String?),
      handledByName: _handlerNameFromJson(json['handledBy']),
      // Added to the list response by the BE (2026-12-04); absent on older BE.
      rejectReason: json['rejectReason'] as String?,
      resultNote: json['resultNote'] as String?,
      createdAt: _dateFromJson(json['createdAt']),
      itemCount: (json['itemCount'] as num?)?.toInt() ?? 0,
    );
  }

  QuoteRequest toEntity() {
    return QuoteRequest(
      id: id,
      contactPhone: contactPhone,
      contactName: contactName,
      content: content,
      status: status,
      rejectReason: rejectReason,
      resultNote: resultNote,
      handledByName: handledByName,
      handledAt: handledAt,
      orderId: orderId,
      orderCode: orderCode,
      createdAt: createdAt,
      itemCount: itemCount,
      items: items.map((e) => e.toEntity()).toList(),
      pricing: pricing,
    );
  }
}
