import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/cart/data/datasources/cart_controller.dart';
import 'package:fa26se275_mobile/features/products/domain/entities/product.dart';

void main() {
  const unitSmall = ProductUnit(id: 'unit-1kg', name: '1kg', price: 50000, isDefault: true);
  const unitLarge = ProductUnit(id: 'unit-25kg', name: '25kg', price: 1000000);
  const product = Product(id: 'p1', name: 'Flour', price: 50000, stock: 5, units: [unitSmall, unitLarge]);
  const unlimitedStockProduct = Product(id: 'p2', name: 'Sugar', price: 20000, stock: 0);

  group('CartController.addProduct', () {
    test('adds a new line for a product not yet in the cart', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 2, unit: unitSmall);

      expect(cart.cart.items, hasLength(1));
      expect(cart.cart.items.single.quantity, 2);
      expect(cart.cart.items.single.unit, unitSmall);
    });

    test('merges quantity when the same product and unit are added again', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 1, unit: unitSmall);
      cart.addProduct(product, quantity: 2, unit: unitSmall);

      expect(cart.cart.items, hasLength(1));
      expect(cart.cart.items.single.quantity, 3);
    });

    test('keeps the same product with a different unit as a separate line', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 1, unit: unitSmall);
      cart.addProduct(product, quantity: 1, unit: unitLarge);

      expect(cart.cart.items, hasLength(2));
      expect(cart.cart.items.map((i) => i.unit?.id), containsAll(['unit-1kg', 'unit-25kg']));
    });

    test('caps quantity at available stock', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 3, unit: unitSmall);
      cart.addProduct(product, quantity: 10, unit: unitSmall);

      expect(cart.cart.items.single.quantity, 5); // product.stock == 5
    });

    test('does not cap quantity for a product with no stock tracking (stock == 0)', () {
      final cart = CartController();
      cart.addProduct(unlimitedStockProduct, quantity: 10);

      expect(cart.cart.items.single.quantity, 10);
    });
  });

  group('CartController.updateQuantity', () {
    test('clamps an increase to the product stock', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 1, unit: unitSmall);
      cart.updateQuantity(product.id, 999, unit: unitSmall);

      expect(cart.cart.items.single.quantity, 5);
    });

    test('removes the line when quantity drops to zero', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 1, unit: unitSmall);
      cart.updateQuantity(product.id, 0, unit: unitSmall);

      expect(cart.cart.items, isEmpty);
    });

    test('only affects the matching unit line', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 1, unit: unitSmall);
      cart.addProduct(product, quantity: 1, unit: unitLarge);
      cart.updateQuantity(product.id, 4, unit: unitSmall);

      final small = cart.cart.items.firstWhere((i) => i.unit?.id == 'unit-1kg');
      final large = cart.cart.items.firstWhere((i) => i.unit?.id == 'unit-25kg');
      expect(small.quantity, 4);
      expect(large.quantity, 1);
    });
  });

  group('CartController.removeProduct', () {
    test('removes only the line matching product and unit', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 1, unit: unitSmall);
      cart.addProduct(product, quantity: 1, unit: unitLarge);
      cart.removeProduct(product.id, unit: unitSmall);

      expect(cart.cart.items, hasLength(1));
      expect(cart.cart.items.single.unit?.id, 'unit-25kg');
    });
  });

  group('Cart totals', () {
    test('subtotal and total reflect per-unit pricing and shipping fee', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 2, unit: unitSmall); // 2 * 50000
      cart.addProduct(product, quantity: 1, unit: unitLarge); // 1 * 1000000

      expect(cart.cart.subtotal, 1100000);
      expect(cart.cart.shippingFee, 25000);
      expect(cart.cart.total, 1125000);
    });

    test('empty cart has zero shipping fee and total', () {
      final cart = CartController();
      expect(cart.cart.shippingFee, 0);
      expect(cart.cart.total, 0);
    });
  });
}
