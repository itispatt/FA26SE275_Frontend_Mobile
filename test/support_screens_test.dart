import 'package:dio/dio.dart';
import 'package:fa26se275_mobile/core/api/support_service.dart';
import 'package:fa26se275_mobile/features/orders/data/models/order_model.dart';
import 'package:fa26se275_mobile/features/orders/domain/entities/order.dart';
import 'package:fa26se275_mobile/features/support/domain/entities/support_request.dart';
import 'package:fa26se275_mobile/features/support/presentation/pages/complaint_screen.dart';
import 'package:fa26se275_mobile/features/support/presentation/pages/refund_request_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dio.dart';

final Order _order = OrderModel.fromJson({
  'id': 'o-1',
  'code': 'ORD-001',
  'status': 'DELIVERED',
  'paymentMethod': 'PAYOS',
  'productsPrice': 300000,
  'total': 295000,
  'items': [
    {'id': 'line-1', 'productName': 'Bột mì', 'unitName': '1kg', 'quantity': 2, 'unitPrice': 150000, 'lineTotal': 300000},
  ],
}).toEntity();

/// Records what would be sent, and fails the first upload on demand.
class _FakeService extends SupportService {
  _FakeService() : super(dio: fakeDio(FakeHttpAdapter((_) => apiOk(null))));

  Map<String, Object?>? sent;
  bool failNextUpload = false;
  String? refundErrorCode;

  @override
  Future<String> uploadEvidence(String path) async {
    if (failNextUpload) {
      failNextUpload = false;
      throw Exception('Ảnh quá lớn (tối đa 5MB).');
    }
    return 'https://x/$path';
  }

  @override
  Future<void> createRefund(
    String orderId, {
    required String bankName,
    required String accountNumber,
    required String accountHolder,
  }) async {
    if (refundErrorCode case final code?) {
      final options = RequestOptions(path: '/');
      throw DioException(
        requestOptions: options,
        response: Response(requestOptions: options, statusCode: 409, data: {'code': code, 'message': 'english'}),
      );
    }
    sent = {'bank': bankName, 'number': accountNumber, 'holder': accountHolder};
  }

  @override
  Future<void> reportMissingItems(
    String orderId, {
    required String description,
    required List<MissingItem> items,
    required List<String> evidenceUrls,
  }) async {
    sent = {
      'description': description,
      'items': {for (final i in items) i.orderItemId: i.quantity},
      'urls': evidenceUrls,
    };
  }
}

/// Opens [screen] from a home page and records what it pops with.
Future<List<bool?>> _open(WidgetTester tester, Widget screen) async {
  final results = <bool?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                results.add(await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => screen))),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fillRefund(WidgetTester tester) async {
  await tester.tap(find.text('Chọn ngân hàng'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Vietcombank'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), '0123 456x789');
  await tester.enterText(find.byType(TextField).at(1), 'Nguyen Van A');
  await _tapVisible(tester, find.text('Gửi yêu cầu'));
}

void main() {
  group('RefundRequestScreen', () {
    testWidgets('points out every missing field and sends nothing', (tester) async {
      final service = _FakeService();
      await _open(tester, RefundRequestScreen(order: _order, service: service));
      await _tapVisible(tester, find.text('Gửi yêu cầu'));

      expect(find.text('Vui lòng chọn ngân hàng.'), findsOneWidget);
      expect(find.text('Số tài khoản gồm 6-20 chữ số.'), findsOneWidget);
      expect(find.text('Vui lòng nhập tên chủ tài khoản.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('asks to confirm, then sends digits only and pops true', (tester) async {
      final service = _FakeService();
      final results = await _open(tester, RefundRequestScreen(order: _order, service: service));
      await _fillRefund(tester);

      expect(find.textContaining('295.000đ vào tài khoản này'), findsOneWidget);
      expect(service.sent, isNull, reason: 'not before the confirmation');
      await tester.tap(find.widgetWithText(TextButton, 'Gửi yêu cầu'));
      await tester.pumpAndSettle();

      expect(service.sent, {'bank': 'Vietcombank', 'number': '0123456789', 'holder': 'NGUYEN VAN A'});
      expect(results, [true]);
    });

    testWidgets('an order that stopped qualifying goes back with a Vietnamese reason', (tester) async {
      final service = _FakeService()..refundErrorCode = 'REFUND_ORDER_STATUS_INVALID';
      final results = await _open(tester, RefundRequestScreen(order: _order, service: service));
      await _fillRefund(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Gửi yêu cầu'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Chỉ hoàn tiền cho đơn đã hủy'), findsOneWidget);
      expect(results, [true]);
    });

    testWidgets('after a rejection, the old details are filled in and leaving untouched asks nothing', (tester) async {
      final service = _FakeService();
      final screen = RefundRequestScreen(
        order: _order,
        service: service,
        rejected: SupportRequest(
          id: 's-1',
          isRefund: true,
          reason: SupportRequestReason.cancelledPaid,
          status: SupportRequestStatus.rejected,
          createdAt: DateTime(2026, 12, 12),
          bankName: 'Ngân hàng lạ',
          accountNumber: '0123456789',
          accountHolder: 'NGUYEN VAN A',
          rejectReason: 'Sai số tài khoản',
        ),
      );
      final results = await _open(tester, screen);
      expect(find.text('Lần trước bị từ chối: Sai số tài khoản'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(results, [null]);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // 0 is the name of a bank that isn't in the list.
      await tester.enterText(find.byType(TextField).at(1), '9876543210');
      await _tapVisible(tester, find.text('Gửi yêu cầu'));
      await tester.tap(find.widgetWithText(TextButton, 'Gửi yêu cầu'));
      await tester.pumpAndSettle();
      expect(service.sent, {'bank': 'Ngân hàng lạ', 'number': '9876543210', 'holder': 'NGUYEN VAN A'});
    });

    testWidgets('leaving with something typed asks first', (tester) async {
      final results = await _open(tester, RefundRequestScreen(order: _order, service: _FakeService()));
      await tester.enterText(find.byType(TextField).at(0), '123');
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Bỏ yêu cầu?'), findsOneWidget);
      await tester.tap(find.text('Bỏ'));
      await tester.pumpAndSettle();
      expect(results, [null]);
    });
  });

  group('ComplaintScreen, missing item', () {
    Widget screen(_FakeService service, List<String> photos) => ComplaintScreen(
      order: _order,
      kind: ComplaintKind.missingItem,
      service: service,
      pickImages: (_) async => photos,
    );

    Future<void> addPhotos(WidgetTester tester) async {
      await _tapVisible(tester, find.text('Thêm ảnh'));
      await tester.tap(find.text('Chọn từ thư viện'));
      await tester.pumpAndSettle();
    }

    testWidgets('needs an item, a description and a photo', (tester) async {
      final service = _FakeService();
      await _open(tester, screen(service, const []));
      await _tapVisible(tester, find.text('Gửi yêu cầu'));

      expect(find.text('Chọn ít nhất một sản phẩm bị thiếu.', skipOffstage: false), findsOneWidget);
      expect(find.text('Vui lòng mô tả vấn đề bạn gặp.', skipOffstage: false), findsOneWidget);
      expect(find.text('Thêm ít nhất một ảnh.', skipOffstage: false), findsOneWidget);
      expect(service.sent, isNull);
    });

    testWidgets('caps the quantity at what was bought, retries a failed photo, then sends', (tester) async {
      final service = _FakeService()..failNextUpload = true;
      final results = await _open(tester, screen(service, const ['a.jpg', 'b.jpg']));

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('Thêm Bột mì'));
        await tester.pump();
      }
      await tester.enterText(find.byType(TextField), 'Thiếu cả hai gói');
      await addPhotos(tester);

      expect(find.text('Ảnh quá lớn (tối đa 5MB).'), findsOneWidget);
      await _tapVisible(tester, find.text('Gửi yêu cầu'));
      expect(service.sent, isNull, reason: 'one photo has no URL yet');

      await _tapVisible(tester, find.text('Thử lại'));
      await _tapVisible(tester, find.text('Gửi yêu cầu'));

      expect(service.sent, {
        'description': 'Thiếu cả hai gói',
        'items': {'line-1': 2},
        'urls': ['https://x/a.jpg', 'https://x/b.jpg'],
      });
      expect(results, [true]);
    });

    testWidgets('keeps at most 5 photos', (tester) async {
      await _open(tester, screen(_FakeService(), [for (var i = 0; i < 7; i++) '$i.jpg']));
      await addPhotos(tester);

      expect(find.text('Ảnh kiện hàng (5/5) *'), findsOneWidget);
      expect(find.text('Thêm ảnh'), findsNothing);
      expect(find.text('Chỉ gửi được tối đa 5 ảnh.'), findsOneWidget);
    });
  });
}
