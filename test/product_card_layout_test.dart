import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/cart/data/datasources/cart_controller.dart';
import 'package:fa26se275_mobile/features/cart/presentation/cart_scope.dart';
import 'package:fa26se275_mobile/features/products/domain/entities/product.dart';
import 'package:fa26se275_mobile/shared/widgets/product_card.dart';

const _unit = ProductUnit(
  id: 'u1',
  name: 'Hộp',
  price: 135000,
  listPrice: 150000,
  isDefault: true,
  weightGram: 500,
);

const _product = Product(
  id: 'p1',
  name: 'Bánh kem dâu tây phủ socola trắng hảo hạng cỡ lớn cho tiệc sinh nhật',
  brand: 'Kinfolk Bakery Atelier',
  price: 135000,
  stock: 20,
  minStock: 2,
  discountPercent: 10,
  units: [_unit],
);

/// Mounts one card in a cell sized exactly the way the Shop grid sizes it
/// (`cardWidth + ProductCard.contentHeight + 1`), at the given text scale.
Future<void> _pumpCard(WidgetTester tester, {required double cardWidth, required double textScale, required bool inCart}) async {
  final cart = CartController();
  if (inCart) cart.addProduct(_product, quantity: 3, unit: _unit);
  final scaler = TextScaler.linear(textScale);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(400, 1000)).copyWith(textScaler: scaler),
        child: CartScope(
          controller: cart,
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: cardWidth,
                height: cardWidth + ProductCard.contentHeight(scaler) + 1,
                child: const ProductCard(product: _product),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  // 360dp phone → (360 - 16*2 - 12) / 2 = 158; 412dp phone → 184.
  for (final width in [158.0, 184.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final inCart in [false, true]) {
        testWidgets('fits its grid cell (width $width, text ×$scale, ${inCart ? 'in cart' : 'not in cart'})', (tester) async {
          await _pumpCard(tester, cardWidth: width, textScale: scale, inCart: inCart);
          // A RenderFlex overflow is reported as a test exception.
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('stepper buttons and add button have 48dp touch targets', (tester) async {
    await _pumpCard(tester, cardWidth: 158, textScale: 1, inCart: true);
    for (final tooltip in ['Giảm số lượng', 'Tăng số lượng']) {
      final size = tester.getSize(find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(Semantics)).first);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }

    await _pumpCard(tester, cardWidth: 158, textScale: 1, inCart: false);
    final button = tester.getSize(find.widgetWithText(ElevatedButton, 'Thêm vào giỏ'));
    expect(button.height, greaterThanOrEqualTo(48));
  });

  testWidgets('tapping + in the stepper updates the cart', (tester) async {
    final cart = CartController()..addProduct(_product, quantity: 1, unit: _unit);
    await tester.pumpWidget(
      MaterialApp(
        home: CartScope(
          controller: cart,
          child: Scaffold(
            body: SizedBox(
              width: 158,
              height: 158 + ProductCard.contentHeight(TextScaler.noScaling) + 1,
              child: const ProductCard(product: _product),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Tăng số lượng'));
    await tester.pump();
    expect(cart.cart.items.single.quantity, 2);
  });
}
