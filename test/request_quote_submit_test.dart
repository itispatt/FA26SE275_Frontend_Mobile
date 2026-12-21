import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fa26se275_mobile/core/network/dio_client.dart';
import 'package:fa26se275_mobile/core/routing/route_paths.dart';
import 'package:fa26se275_mobile/features/quotes/data/models/quote_request_model.dart';
import 'package:fa26se275_mobile/features/quotes/domain/entities/quote_request.dart';
import 'package:fa26se275_mobile/features/quotes/presentation/pages/customer_request_quote_detail_screen.dart';
import 'package:fa26se275_mobile/features/quotes/presentation/pages/customer_request_quote_screen.dart';

import 'helpers/fake_dio.dart';

const _line = {'productUnitId': 'u1', 'quantity': 12, 'productName': 'Bột mì', 'sku': 'BM01', 'unitName': 'Gói'};
const _quote = {
  'id': 'q1', 'contactPhone': '0900000000', 'status': 'PENDING', 'createdAt': '2026-12-19T10:00:00',
  'items': [_line],
  'pricingPreview': {
    'items': [
      {'productUnitId': 'u1', 'quantity': 12, 'originalUnitPrice': 100000, 'unitPrice': 85000, 'lineTotal': 1020000},
    ],
    'subtotalBeforeDiscount': 1200000, 'discountAmount': 180000, 'productsTotal': 1020000,
  },
};

void main() {
  setUpAll(() => dotenv.testLoad(mergeWith: {'API_BASE_URL': 'http://fake.test'}));

  Future<void> submit(WidgetTester tester, {QuoteRequest? edit}) async {
    tester.view
      ..physicalSize = const Size(400, 1700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    DioClient.instance.dio
      ..interceptors.clear()
      ..httpClientAdapter = FakeHttpAdapter((o) {
        if (o.path.endsWith('/users/me')) return apiOk({'phone': '0900000000', 'fullName': 'Khách'});
        if (o.path.contains('request-quotes') && !o.path.endsWith('/me')) return apiOk(_quote);
        if (o.path.contains('categories')) return apiOk(const []);
        return apiOk({'content': const [], 'totalPages': 1, 'number': 0});
      });
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => CustomerRequestQuoteScreen(
            initialEditQuote: edit,
            initialItem: edit == null
                ? const QuoteItem(productUnitId: 'u1', quantity: 12, productName: 'Bột mì', unitName: 'Gói')
                : null,
          ),
        ),
        GoRoute(
          path: RoutePaths.customerRequestQuoteDetail,
          builder: (_, state) => CustomerRequestQuoteDetailScreen(quoteId: state.pathParameters['id']!),
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gửi yêu cầu'));
    await tester.pumpAndSettle();
  }

  void expectPriceShown() {
    expect(find.byType(CustomerRequestQuoteDetailScreen), findsOneWidget);
    expect(find.text('Giá dự kiến'), findsOneWidget);
    expect(find.textContaining('1.020.000'), findsWidgets);
  }

  // One test for both flows: categories are cached in a static future that
  // can't complete in a second test's fake clock.
  testWidgets('sending or editing a request opens it with its estimated price', (tester) async {
    await submit(tester);
    expectPriceShown();
    expect(find.text('Đã gửi yêu cầu đặt sỉ'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Yêu cầu đặt sỉ'), findsOneWidget);
    expect(find.text('Gửi yêu cầu'), findsNothing);

    // A new app, so the second flow starts from a fresh screen.
    await tester.pumpWidget(const SizedBox());
    await submit(tester, edit: QuoteRequestModel.fromJson(_quote).toEntity());
    expectPriceShown();
    expect(find.text('Đã cập nhật yêu cầu đặt sỉ'), findsOneWidget);
  });
}
