import 'package:flutter_test/flutter_test.dart';

import 'package:fa26se275_mobile/features/products/data/models/product_model.dart';
import 'package:fa26se275_mobile/features/products/domain/entities/product.dart';
import 'package:fa26se275_mobile/features/quotes/domain/entities/quote_request.dart';
import 'package:fa26se275_mobile/features/quotes/domain/quote_price_estimator.dart';

/// Product as `GET /products/{id}` sends it. [units] is
/// `id: (conversionFactor, sellingPrice)`.
Product _product(
  String id, {
  required Map<String, (num, num)> units,
  num saleable = 1000,
  num discount = 0,
  num offerStock = 0,
  num? offerPercent,
  List<(num, num)> tiers = const [],
}) => ProductModel.fromJson({
  'productId': id, 'name': id, 'saleableQuantity': saleable, 'discountPercent': discount,
  'expiryDiscountQuantity': offerStock,
  'units': [
    for (final MapEntry(key: unitId, value: (factor, price)) in units.entries)
      {
        'unitId': unitId, 'unitName': unitId, 'conversionFactor': factor, 'base': factor == 1, 'sellingPrice': price,
        'expiryDiscountQuantity': (offerStock / factor).floor(),
        'expiryDiscountUnitPrice': offerPercent == null ? null : price * (100 - offerPercent) / 100,
      },
  ],
  'wholesaleDiscountTiers': [
    for (final (min, percent) in tiers) {'minBaseQuantity': min, 'discountPercent': percent},
  ],
}).toEntity();

QuoteItem _item(String productId, String unitId, int quantity) =>
    QuoteItem(productId: productId, productUnitId: unitId, quantity: quantity);

QuotePricing _estimate(List<QuoteItem> items, List<Product> products) =>
    estimateQuotePricing(items, {for (final p in products) p.id: p});

void main() {
  // Same cases and amounts as the backend's `RequestQuotePricingServiceTest`.
  group('matches the backend', () {
    for (final (quantity, percent) in [(9, 0), (10, 5), (24, 5), (25, 8), (50, 12)]) {
      test('$quantity units reach the $percent% tier', () {
        final product = _product('p', units: {'kg': (1, 100000)}, tiers: [(10, 5), (25, 8), (50, 12)]);
        final pricing = _estimate([_item('p', 'kg', quantity)], [product]);
        expect(pricing.lines['kg']!.appliedDiscountPercent, percent);
        expect(pricing.productsTotal, (100000 - 1000 * percent) * quantity);
      });
    }

    test('units of one product count together, products separately', () {
      final pricing = _estimate(
        [_item('almonds', 'box', 4), _item('almonds', 'bag', 5), _item('flour', 'flourBag', 1)],
        [
          _product('almonds', units: {'bag': (1, 80000), 'box': (5, 330000)}, tiers: [(10, 5), (25, 8)]),
          _product('flour', units: {'flourBag': (1, 50000)}, tiers: [(10, 25)]),
        ],
      );
      expect(pricing.lines['bag']!.wholesaleDiscountPercent, 8);
      expect(pricing.lines['flourBag']!.wholesaleDiscountPercent, isNull);
      expect((pricing.productsTotal, pricing.discountAmount), (1632400, 137600));
    });

    test('the best discount wins per quantity, even when stock is short', () {
      final product = _product(
        'p', units: {'bag': (1, 50000)}, saleable: 7, discount: 10, offerStock: 6, offerPercent: 20, tiers: [(5, 8)],
      );
      final pricing = _estimate([_item('p', 'bag', 8)], [product]);
      final line = pricing.lines['bag']!;
      expect((line.wholesaleDiscountPercent, line.appliedDiscountPercent), (8, 10));
      expect((line.expiryDiscountQuantity, line.expiryDiscountUnitPrice), (6, 40000));
      expect(line.insufficientStock, isTrue);
      expect(pricing.productsTotal, 330000);
    });

    test('units share the offer stock; a stronger wholesale price beats the offer', () {
      final product = _product(
        'p', units: {'bag': (1, 50000), 'box': (5, 250000)}, saleable: 15, offerStock: 6, offerPercent: 20,
        tiers: [(5, 8), (10, 25)],
      );
      final mixed = _estimate([_item('p', 'box', 1), _item('p', 'bag', 1)], [product]);
      expect((mixed.lines['bag']!.expiryDiscountQuantity, mixed.lines['box']!.expiryDiscountQuantity), (1, 1));
      expect(mixed.productsTotal, 240000);

      final wholesale = _estimate([_item('p', 'box', 2), _item('p', 'bag', 1)], [product]);
      expect(wholesale.lines.values.every((l) => !l.hasExpiryDiscount), isTrue);
      expect(wholesale.productsTotal, 412500);
    });

    test('a line that cannot be priced hides the totals only', () {
      final pricing = _estimate(
        [_item('p', 'bag', 2), _item('p', 'gone', 1)],
        [_product('p', units: {'bag': (1, 50000)})],
      );
      expect(pricing.lines['bag']!.lineTotal, 100000);
      expect(pricing.productsTotal, isNull);
    });

    test('a real request: 100 boxes, 8 of them on offer', () {
      final product = _product(
        'cocoa', units: {'Gói': (1, 100000), 'Thùng': (12, 1180000)}, saleable: 500, offerStock: 100, offerPercent: 20,
        tiers: [(30, 10)],
      );
      final line = _estimate([_item('cocoa', 'Thùng', 100)], [product]).lines['Thùng']!;
      expect((line.expiryDiscountQuantity, line.unitPrice, line.lineTotal), (8, 1062000, 105256000));
    });
  });

  test('the next tier is suggested only when it lowers the price', () {
    final product = _product('p', units: {'kg': (1, 1000)}, discount: 6, tiers: [(10, 5), (25, 8), (50, 12)]);
    expect(nextWholesaleTier(product, 1)!.minBaseQuantity, 25);
    expect(nextWholesaleTier(product, 25)!.minBaseQuantity, 50);
    expect(nextWholesaleTier(product, 50), isNull);
  });
}
