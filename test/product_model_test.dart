import 'package:fa26se275_mobile/features/cart/data/datasources/cart_controller.dart';
import 'package:fa26se275_mobile/features/products/data/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json({
  num discountPercent = 0,
  num stockQuantity = 100,
  num? saleableQuantity,
  String status = 'ACTIVE',
  List<Map<String, dynamic>>? units,
}) {
  return {
    'productId': 'p1',
    'name': 'Flour',
    'discountPercent': discountPercent,
    'stockQuantity': stockQuantity,
    'saleableQuantity': ?saleableQuantity,
    'status': status,
    'units': units ?? [_unit(id: 'u-base', name: 'kg', base: true, price: 50000)],
  };
}

Map<String, dynamic> _unit({
  required String id,
  required String name,
  bool base = false,
  bool sale = true,
  num factor = 1,
  num price = 10000,
  String status = 'ACTIVE',
}) {
  return {
    'unitId': id,
    'unitName': name,
    'conversionFactor': factor,
    'base': base,
    'sale': sale,
    'sellingPrice': price,
    'status': status,
    'weightGram': 1000,
  };
}

void main() {
  group('price', () {
    test('applies discountPercent to sellingPrice and keeps the list price', () {
      final product = ProductModel.fromJson(_json(discountPercent: 15)).toEntity();
      final unit = product.units.single;

      expect(unit.listPrice, 50000);
      expect(unit.price, 42500); // 50000 * 85 / 100
      expect(product.price, 42500);
    });

    test('rounds half-up to whole dong like the backend', () {
      final json = _json(discountPercent: 15, units: [_unit(id: 'u', name: 'kg', base: true, price: 12345)]);
      expect(ProductModel.fromJson(json).toEntity().units.single.price, 10493); // 10493.25
    });

    test('no discount leaves price equal to sellingPrice', () {
      final unit = ProductModel.fromJson(_json()).toEntity().units.single;
      expect(unit.price, 50000);
      expect(unit.listPrice, 50000);
    });
  });

  group('stock', () {
    test('uses saleableQuantity over stockQuantity', () {
      final product = ProductModel.fromJson(_json(stockQuantity: 100, saleableQuantity: 7)).toEntity();
      expect(product.stock, 7);
    });

    test('falls back to stockQuantity when saleableQuantity is absent', () {
      expect(ProductModel.fromJson(_json(stockQuantity: 12)).toEntity().stock, 12);
    });

    test('a bigger unit divides stock by its conversionFactor', () {
      final product = ProductModel.fromJson(
        _json(
          saleableQuantity: 50,
          units: [
            _unit(id: 'u-base', name: 'cái', base: true),
            _unit(id: 'u-box', name: 'thùng', factor: 24),
          ],
        ),
      ).toEntity();
      final box = product.units.last;

      expect(product.maxQuantityFor(product.units.first), 50);
      expect(product.maxQuantityFor(box), 2); // floor(50 / 24)
    });

    test('a unit is unavailable until stock covers one of it', () {
      final product = ProductModel.fromJson(
        _json(
          saleableQuantity: 10,
          units: [
            _unit(id: 'u-base', name: 'cái', base: true),
            _unit(id: 'u-box', name: 'thùng', factor: 24),
          ],
        ),
      ).toEntity();

      expect(product.isUnitAvailable(product.units.first), isTrue);
      expect(product.isUnitAvailable(product.units.last), isFalse);
      // Default unit never lands on the one that can't be bought.
      expect(product.defaultUnit?.id, 'u-base');
    });
  });

  group('units', () {
    test('INACTIVE and non-sale units are not sellable', () {
      final product = ProductModel.fromJson(
        _json(
          units: [
            _unit(id: 'u-base', name: 'kg', base: true),
            _unit(id: 'u-removed', name: 'old', status: 'INACTIVE'),
            _unit(id: 'u-internal', name: 'internal', sale: false),
          ],
        ),
      ).toEntity();

      expect(product.sellableUnits.map((u) => u.id), ['u-base']);
    });

    test('a product with no sellable unit is not purchasable', () {
      final product = ProductModel.fromJson(
        _json(units: [_unit(id: 'u-base', name: 'kg', base: true, sale: false)]),
      ).toEntity();

      expect(product.defaultUnit, isNull);
      expect(product.isPurchasable, isFalse);
    });
  });

  group('status', () {
    test('only an ACTIVE product with stock is purchasable', () {
      expect(ProductModel.fromJson(_json()).toEntity().isPurchasable, isTrue);
      expect(ProductModel.fromJson(_json(status: 'INACTIVE')).toEntity().isPurchasable, isFalse);
      expect(ProductModel.fromJson(_json(saleableQuantity: 0)).toEntity().isPurchasable, isFalse);

      final discontinued = ProductModel.fromJson(_json(status: 'DISCONTINUE')).toEntity();
      expect(discontinued.isPurchasable, isFalse);
      expect(discontinued.isDiscontinued, isTrue);
    });
  });

  group('cart cap', () {
    test('caps a bigger unit by its own size, not by base stock', () {
      final product = ProductModel.fromJson(
        _json(
          saleableQuantity: 50,
          units: [
            _unit(id: 'u-base', name: 'cái', base: true),
            _unit(id: 'u-box', name: 'thùng', factor: 24),
          ],
        ),
      ).toEntity();
      final cart = CartController();

      cart.addProduct(product, quantity: 10, unit: product.units.last);

      expect(cart.cart.items.single.quantity, 2);
    });
  });
}
