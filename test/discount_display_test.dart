import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fa26se275_mobile/core/network/dio_client.dart';
import 'package:fa26se275_mobile/core/routing/route_paths.dart';
import 'package:fa26se275_mobile/features/cart/data/datasources/cart_controller.dart';
import 'package:fa26se275_mobile/features/cart/presentation/cart_scope.dart';
import 'package:fa26se275_mobile/features/orders/data/models/order_model.dart';
import 'package:fa26se275_mobile/features/products/data/models/product_model.dart';
import 'package:fa26se275_mobile/features/products/presentation/pages/customer_product_detail_screen.dart';
import 'package:fa26se275_mobile/features/quotes/domain/entities/quote_request.dart';
import 'package:fa26se275_mobile/features/quotes/presentation/pages/customer_request_quote_detail_screen.dart';
import 'package:fa26se275_mobile/shared/widgets/line_price_breakdown.dart';
import 'package:fa26se275_mobile/shared/widgets/product_card.dart';

import 'helpers/fake_dio.dart';

Map<String, dynamic> _product({bool detail = false}) => {
  'productId': 'p1', 'name': 'Bột mì đa dụng', 'sku': 'BM01', 'discountPercent': 10, 'saleableQuantity': 8,
  'nearestSaleableExpiryDate': '2026-12-28',
  'units': [
    {
      'unitId': 'u1', 'unitName': 'Gói', 'base': true, 'sellingPrice': 100000, 'weightGram': 1000,
      'expiryDiscountQuantity': 2, 'expiryDiscountUnitPrice': 60000,
    },
  ],
  if (detail)
    'wholesaleDiscountTiers': [
      {'minBaseQuantity': 10, 'discountPercent': 15},
      {'minBaseQuantity': 50, 'discountPercent': 20.5},
    ],
};

const _flourLine = {
  'productUnitId': 'u1', 'quantity': 12, 'baseUnitName': 'kg', 'wholesaleMinBaseQuantity': 10,
  'wholesaleDiscountPercent': 15, 'appliedDiscountPercent': 15, 'originalUnitPrice': 100000, 'unitPrice': 85000,
  'expiryDiscountQuantity': 2, 'expiryDiscountUnitPrice': 60000, 'lineTotal': 970000, 'insufficientStock': false,
};
const _butterLine = {
  'productUnitId': 'u2', 'quantity': 5, 'originalUnitPrice': 120000, 'unitPrice': 120000, 'appliedDiscountPercent': 0,
  'expiryDiscountQuantity': 0, 'lineTotal': 600000, 'insufficientStock': true,
};

Map<String, dynamic> _quote({Map<String, dynamic>? preview, Map<String, dynamic>? order}) => {
  'id': 'q-12345678', 'contactPhone': '0900000000', 'status': order == null ? 'IN_PROGRESS' : 'ORDERED',
  'createdAt': '2026-12-19T10:00:00', 'pricingPreview': preview, 'orderPricing': order,
  'items': [
    {'productUnitId': 'u1', 'productName': 'Bột mì đa dụng', 'sku': 'BM01', 'unitName': 'Gói', 'quantity': 12},
    {'productUnitId': 'u2', 'productName': 'Bơ lạt', 'sku': 'BL02', 'unitName': 'Hộp', 'quantity': 5},
  ],
};

void _backend(Object? Function(RequestOptions) data) {
  DioClient.instance.dio
    ..interceptors.clear()
    ..httpClientAdapter = FakeHttpAdapter((o) => apiOk(data(o)));
}

void main() {
  // `DioClient` reads its base URL from here.
  setUpAll(() => dotenv.testLoad(mergeWith: {'API_BASE_URL': 'http://fake.test'}));

  void tall(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(400, 1700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpQuote(WidgetTester tester, Map<String, dynamic> quote) async {
    tall(tester);
    _backend((_) => quote);
    await tester.pumpWidget(const MaterialApp(home: CustomerRequestQuoteDetailScreen(quoteId: 'q-12345678')));
    await tester.pumpAndSettle();
  }

  testWidgets('an open request shows estimated prices, line by line', (tester) async {
    await pumpQuote(
      tester,
      _quote(
        preview: {
          'items': [_flourLine, _butterLine],
          'subtotalBeforeDiscount': 1800000, 'discountAmount': 230000, 'productsTotal': 1570000,
        },
      ),
    );
    expect(find.text('Giá dự kiến'), findsOneWidget);
    // Two prices: each has its own quantity, percentage and amount.
    expect(find.text('Giá sỉ (từ 10 kg)'), findsOneWidget);
    expect(find.text('-15%'), findsOneWidget);
    expect(find.textContaining('10 Gói × 85.000'), findsOneWidget);
    expect(find.textContaining('850.000'), findsOneWidget);
    expect(find.text('Giá ưu đãi'), findsOneWidget);
    expect(find.text('-40%'), findsOneWidget);
    expect(find.textContaining('2 Gói × 60.000'), findsOneWidget);
    expect(find.textContaining('120.000'), findsNWidgets(2)); // 2 × 60.000, and the butter's unit price.
    expect(find.text('Thành tiền (12 Gói)'), findsOneWidget);
    expect(find.textContaining('970.000'), findsOneWidget);
    // One price: a single row, no line total.
    expect(find.textContaining('5 Hộp × 120.000'), findsOneWidget);
    expect(find.textContaining('600.000'), findsOneWidget);
    // All amounts end on the same right edge.
    final rights = [
      for (final text in ['850.000', '970.000', '600.000', '1.570.000'])
        tester.getTopRight(find.textContaining(text)).dx,
    ];
    for (final right in rights) {
      expect(right, moreOrLessEquals(rights.first, epsilon: 0.5));
    }
    expect(find.text('Cửa hàng sẽ xác nhận lại số lượng'), findsOneWidget);
    expect(find.textContaining('1.570.000'), findsOneWidget);
  });

  testWidgets('a request whose total is unknown leaves the price to staff', (tester) async {
    await pumpQuote(tester, _quote(preview: {'items': [_flourLine], 'productsTotal': null}));
    expect(find.textContaining('nên chưa có tổng tiền'), findsOneWidget);
    expect(find.text('Tiền hàng dự kiến'), findsNothing);
  });

  testWidgets('an ordered request shows the final price', (tester) async {
    await pumpQuote(
      tester,
      _quote(
        order: {
          'items': [_flourLine, _butterLine],
          'productsTotal': 1570000, 'shippingFee': 45000, 'orderDiscountAmount': 0, 'voucherDiscountAmount': 0,
          'total': 1615000,
        },
      ),
    );
    expect(find.text('Giá đã chốt'), findsOneWidget);
    expect(find.textContaining('1.615.000'), findsOneWidget);
    expect(find.text('Mã giảm giá'), findsNothing);
  });

  testWidgets('a request without pricing looks as before', (tester) async {
    await pumpQuote(tester, _quote());
    expect(find.text('x12'), findsOneWidget);
    expect(find.text('Giá dự kiến'), findsNothing);
  });

  testWidgets('product detail completes a list product and opens a prefilled request', (tester) async {
    tall(tester);
    _backend((o) => o.path.endsWith('/p1') ? _product(detail: true) : const []);
    Object? extra;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => CustomerProductDetailScreen(
            productId: 'p1',
            initialProduct: ProductModel.fromJson(_product()).toEntity(),
          ),
        ),
        GoRoute(
          path: RoutePaths.customerRequestQuote,
          builder: (_, state) {
            extra = state.extra;
            return const Text('form');
          },
        ),
      ],
    );
    await tester.pumpWidget(
      CartScope(controller: CartController(), child: MaterialApp.router(routerConfig: router)),
    );
    expect(find.text('Bột mì đa dụng'), findsWidgets); // Before the detail response.
    expect(find.text('Giá đặt sỉ'), findsNothing);
    await tester.pumpAndSettle();

    expect(find.textContaining('Còn 2 Gói giá 60.000'), findsOneWidget);
    expect(find.text('Giá ưu đãi'), findsNWidgets(2)); // The note and the breakdown.
    expect(find.textContaining(RegExp('cận hạn', caseSensitive: false)), findsNothing);
    // The expiry date sits at the end of the page, away from the price note.
    expect(find.text('Hạn sử dụng gần nhất', skipOffstage: false), findsOneWidget);
    expect(find.text('28/12/2026', skipOffstage: false), findsOneWidget);
    expect(find.text('giảm 20,5%'), findsOneWidget);

    await tester.tap(find.byTooltip('Tăng số lượng'));
    await tester.pump();
    await tester.tap(find.byTooltip('Tăng số lượng'));
    await tester.pump();
    expect(find.textContaining('210.000'), findsNWidgets(2)); // The breakdown and the bottom bar.
    expect(find.textContaining('1 Gói × 90.000'), findsOneWidget);
    expect(find.textContaining('2 Gói × 60.000'), findsOneWidget);

    await tester.tap(find.text('Gửi yêu cầu đặt sỉ'));
    await tester.pumpAndSettle();
    final item = extra! as QuoteItem;
    expect((item.productUnitId, item.quantity, item.productName), ('u1', 3, 'Bột mì đa dụng'));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the card badge names the expiry price and fits (text ×$scale)', (tester) async {
      final scaler = TextScaler.linear(scale);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(400, 1000), textScaler: scaler),
            child: CartScope(
              controller: CartController(),
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 158,
                    height: 158 + ProductCard.contentHeight(scaler) + 1,
                    child: ProductCard(product: ProductModel.fromJson(_product()).toEntity()),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Ưu đãi 60.000'), findsOneWidget);
    });
  }

  testWidgets('without the original price, the offer shows no percentage', (tester) async {
    final pricing = OrderItemModel.fromJson({
      'quantity': 3, 'unitPrice': 90000, 'lineTotal': 240000,
      'expiryDiscountQuantity': 1, 'expiryDiscountUnitPrice': 60000, 'originalUnitPrice': null,
    }).pricing!;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LinePriceBreakdown(pricing: pricing, unitName: 'Gói')),
      ),
    );
    expect(find.text('Giá thường'), findsOneWidget);
    expect(find.textContaining('180.000'), findsOneWidget);
    expect(find.textContaining('1 Gói × 60.000'), findsOneWidget);
    expect(find.textContaining('240.000'), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
    expect(find.textContaining('Giá gốc'), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('a large split line fits a narrow phone (text ×$scale)', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 900)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final pricing = OrderItemModel.fromJson({
        'quantity': 100, 'unitPrice': 1062000, 'lineTotal': 105256000, 'originalUnitPrice': 1180000,
        'wholesaleMinBaseQuantity': 30, 'wholesaleDiscountPercent': 10, 'appliedDiscountPercent': 10,
        'baseUnitName': 'Gói', 'expiryDiscountQuantity': 8, 'expiryDiscountUnitPrice': 944000,
      }).pricing!;
      expect((pricing.regularTotal, pricing.expiryDiscountTotal, pricing.expiryDiscountPercent), (97704000, 7552000, 20));
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: const Size(320, 900), textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: LinePriceBreakdown(pricing: pricing, unitName: 'Thùng'),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      // The quantity keeps a usable width next to its amount.
      expect(tester.getSize(find.textContaining('92 Thùng ×')).width, greaterThan(80));
    });
  }

  test('the product discount is named when it beats the wholesale tier', () {
    final pricing = OrderItemModel.fromJson({..._flourLine, 'appliedDiscountPercent': 20}).pricing!;
    expect(pricing.usesWholesaleTier, isFalse);
  });
}
