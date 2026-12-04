import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/cart_service.dart';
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
    test('subtotal reflects per-unit pricing', () {
      final cart = CartController();
      cart.addProduct(product, quantity: 2, unit: unitSmall); // 2 * 50000
      cart.addProduct(product, quantity: 1, unit: unitLarge); // 1 * 1000000

      expect(cart.cart.subtotal, 1100000);
    });

    test('empty cart has a zero subtotal', () {
      expect(CartController().cart.subtotal, 0);
    });
  });

  test('parses a server cart line', () {
    final line = CartService.parseLine({
      'id': 'i1', 'productId': 'p1', 'productName': 'Flour', 'uomId': 'u1', 'unitName': 'Gói',
      'unitPrice': 45000, 'originalUnitPrice': 50000, 'discountPercent': 10,
      'quantity': 5.000, 'availableQuantity': 3, 'purchasable': false,
    });

    expect(line.item.subtotal, 225000);
    expect(line.item.unit!.listPrice, 50000);
    expect(line.item.availableQuantity, 3);
    expect(line.item.purchasable, isFalse);
  });

  group('server sync', () {
    late _FakeCartService server;
    late CartController cart;

    Future<void> signIn() async {
      cart.signIn('u1', service: server);
      await cart.settled;
    }

    setUp(() {
      server = _FakeCartService();
      cart = CartController();
    });

    test('loads the server cart and adds the guest lines to it', () async {
      server.lines['unit-1kg'] = 1;
      cart.addProduct(product, quantity: 2, unit: unitSmall);
      cart.addProduct(product, quantity: 1, unit: unitLarge);
      await signIn();

      expect(server.lines, {'unit-1kg': 3, 'unit-25kg': 1});
      expect({for (final i in cart.cart.items) i.unit!.id: i.quantity}, server.lines);
    });

    test('pushes add, update and delete, coalescing rapid taps', () async {
      await signIn();
      cart.addProduct(product, unit: unitSmall);
      cart.updateQuantity(product.id, 2, unit: unitSmall);
      cart.updateQuantity(product.id, 4, unit: unitSmall);
      await cart.settled;
      expect(server.lines, {'unit-1kg': 4});

      cart.updateQuantity(product.id, 2, unit: unitSmall);
      await cart.settled;
      expect(server.lines, {'unit-1kg': 2});

      cart.clear();
      await cart.settled;
      expect(server.lines, isEmpty);
      expect(server.writes, ['add', 'update', 'remove']);
    });

    test('removes several lines with one call', () async {
      server.lines.addAll({'unit-1kg': 1, 'unit-25kg': 2});
      await signIn();
      cart.clear();
      await cart.settled;

      expect(server.lines, isEmpty);
      expect(server.writes, ['remove']);
    });

    test('restores lines when a removal is refused', () async {
      server.lines.addAll({'unit-1kg': 1, 'unit-25kg': 2});
      await signIn();
      server.refuse = true;
      cart.clear();
      await cart.settled;

      expect(cart.cart.items, hasLength(2));
    });

    test('rolls back and reports a refused change', () async {
      server.lines['unit-1kg'] = 1;
      await signIn();
      final errors = <String>[];
      cart.errors.listen(errors.add);
      server.refuse = true;
      cart.updateQuantity(product.id, 3, unit: unitSmall);
      await cart.settled;
      await Future<void>.delayed(Duration.zero);

      expect(cart.cart.items.single.quantity, 1);
      expect(errors, hasLength(1));
    });

    test('refresh picks up changes made elsewhere', () async {
      server.lines['unit-1kg'] = 1;
      await signIn();
      server.lines
        ..clear()
        ..['unit-25kg'] = 2;
      await cart.refresh();

      expect(cart.cart.items.single.unit!.id, 'unit-25kg');
      expect(cart.cart.items.single.quantity, 2);
    });

    test('signing out empties the device but keeps the server cart', () async {
      await signIn();
      cart.addProduct(product, unit: unitSmall);
      await cart.settled;
      cart.signOut();

      expect(cart.cart.items, isEmpty);
      expect(server.lines, {'unit-1kg': 1});
    });
  });
}

/// Server cart held as unit id -> quantity.
class _FakeCartService implements CartService {
  final lines = <String, int>{};
  final writes = <String>[];
  bool refuse = false;

  List<RemoteCartLine> get _all => [
    for (final e in lines.entries)
      CartService.parseLine({
        'id': 'item-${e.key}',
        'productId': 'p1',
        'uomId': e.key,
        'quantity': e.value,
        'availableQuantity': 100,
        'unitPrice': 1000,
      }),
  ];

  void _write(String name) {
    if (refuse) throw Exception('refused');
    writes.add(name);
  }

  @override
  Future<List<RemoteCartLine>> fetch() async => _all;

  @override
  Future<List<RemoteCartLine>> add({required String productId, required String uomId, required int quantity}) async {
    _write('add');
    lines[uomId] = (lines[uomId] ?? 0) + quantity;
    return _all;
  }

  @override
  Future<List<RemoteCartLine>> update(String itemId, int quantity) async {
    _write('update');
    lines[itemId.substring(5)] = quantity;
    return _all;
  }

  @override
  Future<List<RemoteCartLine>> removeMany(List<String> itemIds) async {
    _write('remove');
    for (final id in itemIds) {
      lines.remove(id.substring(5));
    }
    return _all;
  }
}
