/// How the price of one line was worked out, on an order (`OrderItemResponse`),
/// a wholesale request (`RequestQuoteLinePrice`) or the cart. All amounts come from the
/// backend; only the split of [lineTotal] between its two prices, and the
/// percentage behind the lower one, are derived from them.
class LinePricing {
  const LinePricing({
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
    this.originalUnitPrice,
    this.appliedDiscountPercent,
    this.wholesaleDiscountPercent,
    this.wholesaleMinBaseQuantity,
    this.baseUnitName,
    this.expiryDiscountQuantity = 0,
    this.expiryDiscountUnitPrice,
    this.insufficientStock = false,
  });

  /// Both responses use the same field names for what they share.
  factory LinePricing.fromJson(Map<String, dynamic> json) {
    double? number(String key) => (json[key] as num?)?.toDouble();
    return LinePricing(
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      unitPrice: number('unitPrice') ?? 0,
      lineTotal: number('lineTotal') ?? 0,
      originalUnitPrice: number('originalUnitPrice'),
      appliedDiscountPercent: number('appliedDiscountPercent'),
      wholesaleDiscountPercent: number('wholesaleDiscountPercent'),
      wholesaleMinBaseQuantity: number('wholesaleMinBaseQuantity'),
      baseUnitName: json['baseUnitName'] as String?,
      expiryDiscountQuantity: (json['expiryDiscountQuantity'] as num?)?.toInt() ?? 0,
      expiryDiscountUnitPrice: number('expiryDiscountUnitPrice'),
      insufficientStock: json['insufficientStock'] as bool? ?? false,
    );
  }

  final int quantity;

  /// Price of the units not sold at [expiryDiscountUnitPrice].
  final double unitPrice;
  final double lineTotal;

  /// Before any discount. `null` on orders the customer placed themselves: the
  /// backend only keeps it for wholesale requests and the orders made from them.
  final double? originalUnitPrice;

  /// The larger of the product's own discount and the wholesale tier's: they
  /// don't add up.
  final double? appliedDiscountPercent;

  /// The tier the requested quantity reached, even when the product's own
  /// discount beat it (see [usesWholesaleTier]).
  final double? wholesaleDiscountPercent;
  final double? wholesaleMinBaseQuantity;
  final String? baseUnitName;

  final int expiryDiscountQuantity;
  final double? expiryDiscountUnitPrice;

  /// Wholesale preview only: the shop doesn't have enough right now.
  final bool insufficientStock;

  bool get hasExpiryDiscount => expiryDiscountQuantity > 0 && expiryDiscountUnitPrice != null;

  int get regularQuantity => hasExpiryDiscount ? quantity - expiryDiscountQuantity : quantity;

  bool get usesWholesaleTier =>
      wholesaleDiscountPercent != null &&
      (appliedDiscountPercent == null || appliedDiscountPercent == wholesaleDiscountPercent);

  /// Amount of the units sold at [expiryDiscountUnitPrice].
  double get expiryDiscountTotal => hasExpiryDiscount ? expiryDiscountUnitPrice! * expiryDiscountQuantity : 0;

  /// The rest of [lineTotal], so both parts always add up to it.
  double get regularTotal => lineTotal - expiryDiscountTotal;

  /// How far [expiryDiscountUnitPrice] is below the original price, to one
  /// decimal; `null` when the original price is unknown.
  double? get expiryDiscountPercent {
    final original = originalUnitPrice;
    if (!hasExpiryDiscount || original == null || original <= expiryDiscountUnitPrice!) return null;
    return ((1 - expiryDiscountUnitPrice! / original) * 1000).round() / 10;
  }
}
