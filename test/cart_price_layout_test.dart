import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fa26se275_mobile/core/network/dio_client.dart';
import 'package:fa26se275_mobile/features/cart/data/datasources/cart_controller.dart';
import 'package:fa26se275_mobile/features/cart/domain/entities/cart.dart';
import 'package:fa26se275_mobile/features/cart/presentation/cart_scope.dart';
import 'package:fa26se275_mobile/features/cart/presentation/pages/customer_cart_screen.dart';
import 'package:fa26se275_mobile/features/cart/presentation/pages/customer_checkout_screen.dart';
import 'package:fa26se275_mobile/features/products/data/models/product_model.dart';

import 'helpers/fake_dio.dart';

/// 10% off, 8 boxes of it on offer at 20% off.
final _cocoa = ProductModel.fromJson({
  'productId': 'p1', 'name': 'Bột ca cao', 'saleableQuantity': 100, 'discountPercent': 10,
  'units': [
    {
      'unitId': 'u1', 'unitName': 'Thùng', 'base': true, 'sellingPrice': 1180000,
      'expiryDiscountQuantity': 8, 'expiryDiscountUnitPrice': 944000,
    },
  ],
}).toEntity();

final _sprinkles = ProductModel.fromJson({
  'productId': 'p2', 'name': 'Hạt rắc', 'saleableQuantity': 100,
  'units': [
    {'unitId': 'u2', 'unitName': 'hộp', 'base': true, 'sellingPrice': 18000},
  ],
}).toEntity();

void main() {
  setUpAll(() => dotenv.testLoad(mergeWith: {'API_BASE_URL': 'http://fake.test'}));

  setUp(() {
    DioClient.instance.dio
      ..interceptors.clear()
      ..httpClientAdapter = FakeHttpAdapter((_) => apiOk(const []));
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view
      ..physicalSize = Size(400, 2600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cart = CartController()
      ..addProduct(_cocoa, quantity: 20, unit: _cocoa.units.single)
      ..addProduct(_sprinkles, unit: _sprinkles.units.single);
    await tester.pumpWidget(
      CartScope(
        controller: cart,
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  void expectSplitPrices() {
    expect(find.text('Giảm giá sản phẩm'), findsOneWidget);
    expect(find.text('-10%'), findsOneWidget);
    expect(find.textContaining('12 Thùng × 1.062.000'), findsOneWidget);
    expect(find.textContaining('12.744.000'), findsOneWidget);
    expect(find.text('Giá ưu đãi'), findsOneWidget);
    expect(find.text('-20%'), findsOneWidget);
    expect(find.textContaining('8 Thùng × 944.000'), findsOneWidget);
    expect(find.textContaining('7.552.000'), findsOneWidget);
    expect(find.text('Thành tiền (20 Thùng)'), findsOneWidget);
    expect(find.textContaining('20.296.000'), findsOneWidget);
    expect(find.textContaining('1 hộp × 18.000'), findsOneWidget);
  }

  testWidgets('the cart shows each price with its own amount', (tester) async {
    await pump(tester, const CustomerCartScreen());
    expectSplitPrices();
  });

  testWidgets('checkout shows the same breakdown', (tester) async {
    final items = [
      CartItem(product: _cocoa, quantity: 20, unit: _cocoa.units.single),
      CartItem(product: _sprinkles, quantity: 1, unit: _sprinkles.units.single),
    ];
    await pump(tester, CustomerCheckoutScreen(request: CheckoutRequest(items: items)));
    expectSplitPrices();
  });
}
