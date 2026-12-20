import '../../orders/domain/entities/line_pricing.dart';
import '../../products/domain/entities/product.dart';
import 'entities/quote_request.dart';

/// Estimates what a wholesale request will cost before it is sent.
///
/// The backend only prices a saved request, so this mirrors its
/// `RequestQuotePricingService.preview`; keep the two in step. It is a preview
/// only: once sent, every amount shown comes from the backend.
///
/// [products] (by id) must come from `GET /products/{id}`, the only response
/// with wholesale tiers. A line whose product is missing or can't be ordered
/// is left out, and the totals are then `null`.
QuotePricing estimateQuotePricing(List<QuoteItem> items, Map<String, Product> products) {
  final lines = <({Product product, ProductUnit unit, int quantity})>[];
  for (final item in items) {
    final product = products[item.productId];
    final unit = product?.sellableUnits.where((u) => u.id == item.productUnitId).firstOrNull;
    if (product == null || unit == null || product.isDiscontinued) continue;
    if ((unit.listPrice ?? 0) <= 0 || unit.conversionFactor <= 0) continue;
    lines.add((product: product, unit: unit, quantity: item.quantity));
  }
  // The offer stock goes to the smallest units first.
  lines.sort((a, b) {
    final byFactor = a.unit.conversionFactor.compareTo(b.unit.conversionFactor);
    return byFactor != 0 ? byFactor : a.unit.id.compareTo(b.unit.id);
  });

  final requested = requestedBaseQuantities(items, products);
  final offerRemaining = <String, double>{};
  final priced = <String, LinePricing>{};
  var subtotal = 0.0;
  var total = 0.0;
  for (final (:product, :unit, :quantity) in lines) {
    final base = requested[product.id]!;
    final tier = _tierFor(product, base);
    final percent = _max(product.discountPercent, tier?.discountPercent ?? 0);
    final original = discountedUnitPrice(unit.listPrice!, 0);
    final unitPrice = discountedUnitPrice(unit.listPrice!, percent);

    // The offer never adds to the other discounts: the lower price wins.
    final offer = unit.expiryDiscountPrice;
    final offerPrice = offer != null && offer < unitPrice ? offer : null;
    var offerQuantity = 0;
    if (offerPrice != null) {
      final remaining = offerRemaining[product.id] ?? product.expiryDiscountBaseQuantity;
      final available = (remaining / unit.conversionFactor + 1e-9).floor();
      offerQuantity = available < quantity ? available : quantity;
      offerRemaining[product.id] = remaining - offerQuantity * unit.conversionFactor;
    }

    final lineTotal = unitPrice * (quantity - offerQuantity) + (offerPrice ?? 0) * offerQuantity;
    subtotal += original * quantity;
    total += lineTotal;
    priced[unit.id] = LinePricing(
      quantity: quantity,
      unitPrice: unitPrice,
      lineTotal: lineTotal,
      originalUnitPrice: original,
      appliedDiscountPercent: percent,
      wholesaleDiscountPercent: tier?.discountPercent,
      wholesaleMinBaseQuantity: tier?.minBaseQuantity,
      baseUnitName: product.baseUnitName,
      expiryDiscountQuantity: offerQuantity,
      expiryDiscountUnitPrice: offerQuantity > 0 ? offerPrice : null,
      insufficientStock: product.stock < base,
    );
  }
  if (priced.length != items.length) return QuotePricing(isFinal: false, lines: priced);
  return QuotePricing(
    isFinal: false,
    lines: priced,
    subtotalBeforeDiscount: subtotal,
    discountAmount: subtotal - total,
    productsTotal: total,
  );
}

/// Base units requested per product id. Every unit of a product counts towards
/// the same tier.
Map<String, double> requestedBaseQuantities(List<QuoteItem> items, Map<String, Product> products) {
  final result = <String, double>{};
  for (final item in items) {
    final unit = products[item.productId]?.sellableUnits.where((u) => u.id == item.productUnitId).firstOrNull;
    if (unit == null) continue;
    result[item.productId] = (result[item.productId] ?? 0) + unit.conversionFactor * item.quantity;
  }
  return result;
}

/// The closest tier that would lower the price further, or `null`.
WholesaleTier? nextWholesaleTier(Product product, double requestedBaseQuantity) {
  final current = _max(product.discountPercent, _tierFor(product, requestedBaseQuantity)?.discountPercent ?? 0);
  WholesaleTier? next;
  for (final tier in product.wholesaleTiers) {
    if (tier.minBaseQuantity <= requestedBaseQuantity || tier.discountPercent <= current) continue;
    if (next == null || tier.minBaseQuantity < next.minBaseQuantity) next = tier;
  }
  return next;
}

/// The highest tier the quantity reaches.
WholesaleTier? _tierFor(Product product, double requestedBaseQuantity) {
  WholesaleTier? reached;
  for (final tier in product.wholesaleTiers) {
    if (tier.minBaseQuantity > requestedBaseQuantity) continue;
    if (reached == null || tier.minBaseQuantity > reached.minBaseQuantity) reached = tier;
  }
  return reached;
}

double _max(double a, double b) => a > b ? a : b;
