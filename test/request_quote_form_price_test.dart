import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fa26se275_mobile/core/network/dio_client.dart';
import 'package:fa26se275_mobile/features/quotes/domain/entities/quote_request.dart';
import 'package:fa26se275_mobile/features/quotes/presentation/pages/customer_request_quote_screen.dart';

import 'helpers/fake_dio.dart';

const _product = {
  'productId': 'p1', 'name': 'Bột mì', 'sku': 'BM01', 'saleableQuantity': 100,
  'units': [
    {'unitId': 'u1', 'unitName': 'Gói', 'base': true, 'sellingPrice': 100000},
  ],
  'wholesaleDiscountTiers': [
    {'minBaseQuantity': 10, 'discountPercent': 15},
  ],
};

void main() {
  setUpAll(() => dotenv.testLoad(mergeWith: {'API_BASE_URL': 'http://fake.test'}));

  testWidgets('the form prices the request as quantities change, and recovers from a failed load', (tester) async {
    tester.view
      ..physicalSize = const Size(400, 1700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var detailFails = true;
    DioClient.instance.dio
      ..interceptors.clear()
      ..httpClientAdapter = FakeHttpAdapter((o) {
        if (o.path.endsWith('/users/me')) return apiOk({'phone': '0900000000', 'fullName': 'Khách'});
        if (o.path.contains('categories')) return apiOk(const []);
        if (o.path.endsWith('/p1')) return detailFails ? apiError('INTERNAL_ERROR', status: 500) : apiOk(_product);
        return apiOk({'content': const [], 'totalPages': 1, 'number': 0});
      });
    await tester.pumpWidget(
      const MaterialApp(
        home: CustomerRequestQuoteScreen(
          initialItem: QuoteItem(
            productUnitId: 'u1', productId: 'p1', quantity: 9, productName: 'Bột mì', unitName: 'Gói',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa tính được giá'), findsOneWidget);
    expect(find.textContaining('Tiền hàng dự kiến'), findsNothing);
    expect(find.text('Gửi yêu cầu'), findsOneWidget);

    detailFails = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Tiền hàng dự kiến (1 sản phẩm)'), findsOneWidget);
    expect(find.textContaining('900.000'), findsNWidgets(2)); // The line and the total.
    expect(find.text('Đặt từ 10 Gói để được giảm 15%'), findsOneWidget);

    await tester.tap(find.byTooltip('Tăng số lượng'));
    await tester.pump();
    expect(find.text('Giá sỉ (từ 10 Gói)'), findsOneWidget);
    expect(find.textContaining('850.000'), findsNWidgets(2));
    expect(find.textContaining('-150.000'), findsOneWidget);
    expect(find.textContaining('Đặt từ'), findsNothing);

    expect(
      tester.getCenter(find.text('Thêm sản phẩm')).dx,
      moreOrLessEquals(200, epsilon: 20), // The label sits right of its icon.
    );

    // Contact details come first.
    expect(
      tester.getTopLeft(find.text('Thông tin liên hệ')).dy,
      lessThan(tester.getTopLeft(find.text('Sản phẩm đặt sỉ')).dy),
    );
  });
}
