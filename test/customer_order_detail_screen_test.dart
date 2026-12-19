import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/order_service.dart';
import 'package:fa26se275_mobile/core/api/payment_service.dart';
import 'package:fa26se275_mobile/core/api/support_service.dart';
import 'package:fa26se275_mobile/features/orders/presentation/pages/customer_order_detail_screen.dart';
import 'package:fa26se275_mobile/shared/widgets/stepper_animated.dart';

import 'helpers/fake_dio.dart';

const _orderPath = '/api/v1/orders/o-1';
const _cancelPath = '/api/v1/orders/o-1/cancel';
const _payosPath = '/api/v1/payments/orders/o-1/payos-link';
const _historyPath = '/api/v1/orders/o-1/history';
const _supportPath = '/api/v1/orders/o-1/support-requests';
const _eligibilityPath = '/api/v1/orders/o-1/refund-eligibility';

Map<String, dynamic> _json({
  String status = 'PENDING',
  String method = 'COD',
  String? voucherCode,
  double voucherDiscount = 30000,
  double total = 295000,
}) => {
  'id': 'o-1',
  'code': 'ORD-001',
  'status': status,
  'paymentMethod': method,
  'createdAt': '2026-12-01T10:00:00',
  'productsPrice': 300000,
  'shippingFee': 25000,
  'total': total,
  'voucherCode': voucherCode,
  'voucherDiscountAmount': voucherCode == null ? null : voucherDiscount,
  'receiverName': 'An',
  'receiverPhone': '0900000000',
  'fullAddress': '1 Đường A, P1, Q1, TP',
  'items': [
    {'productId': 'p', 'productUnitId': 'u', 'productName': 'Bột mì', 'unitName': '1kg', 'quantity': 2, 'unitPrice': 150000, 'lineTotal': 300000},
  ],
};

/// A scriptable backend for one order (`o-1`).
class _Backend {
  _Backend(this.current);

  /// What `GET /orders/o-1` returns now.
  Map<String, dynamic> current;

  /// Optional script: each GET pops the next entry (the last one repeats).
  List<Map<String, dynamic>>? script;

  /// What `PATCH …/cancel` returns, or an error code instead.
  Map<String, dynamic>? cancelResponse;
  String? cancelErrorCode;

  /// `POST …/payos-link`: an already-paid order (null url), or an error code.
  String? payosErrorCode;
  Map<String, dynamic>? onPayosPaidBecomes;

  /// What `GET …/history` returns (oldest first), or an error when
  /// [historyFails].
  List<Map<String, dynamic>> history = [];
  bool historyFails = false;

  /// `GET …/support-requests` and `…/refund-eligibility`.
  List<Map<String, dynamic>> supportRequests = [];
  bool supportFails = false;
  bool refundable = false;

  late final FakeHttpAdapter adapter = FakeHttpAdapter(_respond);

  List<RequestOptions> get gets => adapter.requests.where((r) => r.method == 'GET' && r.path == _orderPath).toList();
  List<RequestOptions> get cancels => adapter.requests.where((r) => r.path == _cancelPath).toList();
  List<RequestOptions> get payosLinks => adapter.requests.where((r) => r.path == _payosPath).toList();

  ResponseBody _respond(RequestOptions o) {
    if (o.method == 'GET' && o.path == _orderPath) {
      final s = script;
      if (s != null && s.isNotEmpty) current = s.length > 1 ? s.removeAt(0) : s.first;
      return apiOk(current);
    }
    if (o.method == 'GET' && o.path == _historyPath) {
      return historyFails ? apiError('INTERNAL_ERROR', status: 500) : apiOk(history);
    }
    if (o.path == _cancelPath) {
      return cancelErrorCode != null ? apiError(cancelErrorCode!) : apiOk(cancelResponse);
    }
    if (o.path == _payosPath) {
      if (payosErrorCode != null) return apiError(payosErrorCode!);
      if (onPayosPaidBecomes != null) current = onPayosPaidBecomes!;
      return apiOk({'paymentId': 'pay-1', 'checkoutUrl': null});
    }
    if (o.path == _supportPath) {
      return supportFails ? apiError('INTERNAL_ERROR', status: 500) : apiOk(supportRequests);
    }
    if (o.path == _eligibilityPath) return apiOk(refundable);
    return apiError('NOT_FOUND', status: 404);
  }
}

Future<void> _pump(WidgetTester tester, _Backend backend) async {
  final dio = fakeDio(backend.adapter);
  await tester.pumpWidget(
    MaterialApp(
      // "Reduce motion": the status stepper pulses forever otherwise, and
      // pumpAndSettle would never return.
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: CustomerOrderDetailScreen(
        orderId: 'o-1',
        orderService: OrderService(dio: dio),
        paymentService: PaymentService(dio: dio),
        supportService: SupportService(dio: dio),
        paymentPollInterval: const Duration(milliseconds: 10),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The history sits behind a dropdown that starts closed.
Future<void> _openHistory(WidgetTester tester) async {
  final header = find.text('Lịch sử đơn hàng');
  await tester.scrollUntilVisible(header, 200, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(header);
  await tester.pumpAndSettle();
  await tester.tap(header);
  await tester.pumpAndSettle();
}

/// Lets the (10 ms) payment poll run to the end.
Future<void> _drainPolls(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  final finder = find.widgetWithText(ElevatedButton, label);
  // The list is lazy: a button far enough below the fold isn't built yet.
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  group('voucher on the order', () {
    testWidgets('shows the code and the discount that was actually charged, and the order total', (tester) async {
      await _pump(tester, _Backend(_json(voucherCode: 'SALE10', voucherDiscount: 30000, total: 295000)));

      expect(find.text('Mã giảm giá (SALE10)'), findsOneWidget);
      expect(find.text('-30.000đ'), findsOneWidget);
      expect(find.text('295.000đ'), findsOneWidget, reason: 'total comes from OrderResponse, not recomputed');
    });

    testWidgets('an order without a voucher has no voucher row', (tester) async {
      await _pump(tester, _Backend(_json(total: 325000)));

      expect(find.textContaining('Mã giảm giá'), findsNothing);
      expect(find.text('325.000đ'), findsOneWidget);
    });

    testWidgets('a cancelled order with a voucher says it was given back', (tester) async {
      await _pump(tester, _Backend(_json(status: 'CANCELLED', voucherCode: 'SALE10')));

      expect(find.text('Mã giảm giá SALE10 đã được hoàn lại.'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Hủy đơn hàng'), findsNothing);
    });
  });

  group('waiting for a PAYOS payment', () {
    testWidgets('an unpaid PAYOS order shows the pending banner with pay-again and re-check', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'));
      await _pump(tester, backend);
      await _drainPolls(tester);

      expect(find.text('Đơn hàng đang chờ thanh toán'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Tiến hành thanh toán'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Kiểm tra lại'), findsOneWidget);
    });

    testWidgets('on opening it re-reads the order while the webhook may still be on its way', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'));
      await _pump(tester, backend);
      await _drainPolls(tester);

      expect(backend.gets, hasLength(7), reason: '1 load + 6 poll attempts, then it stops');
    });

    testWidgets('the banner disappears by itself once the webhook marks the order paid', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'))
        ..script = [
          _json(status: 'AWAITING_PAYMENT', method: 'PAYOS'), // load
          _json(status: 'AWAITING_PAYMENT', method: 'PAYOS'), // poll 1
          _json(status: 'PENDING', method: 'PAYOS'), // poll 2: webhook landed
        ];
      await _pump(tester, backend);
      await _drainPolls(tester);

      expect(find.text('Đơn hàng đang chờ thanh toán'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, 'Tiến hành thanh toán'), findsNothing);
      expect(backend.gets, hasLength(3), reason: 'stops polling once paid');
    });

    testWidgets('a COD order never shows the payment banner nor polls', (tester) async {
      final backend = _Backend(_json(status: 'PENDING', method: 'COD'));
      await _pump(tester, backend);
      await _drainPolls(tester);

      expect(find.text('Đơn hàng đang chờ thanh toán'), findsNothing);
      expect(backend.gets, hasLength(1));
    });

    testWidgets('"Tiến hành thanh toán" on an order that turns out to be paid refreshes it instead of opening a page', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'))
        ..onPayosPaidBecomes = _json(status: 'PENDING', method: 'PAYOS');
      await _pump(tester, backend);
      await _drainPolls(tester);

      await _tapButton(tester, 'Tiến hành thanh toán');
      await tester.pumpAndSettle();
      await _drainPolls(tester);

      expect(backend.payosLinks, hasLength(1));
      expect(find.text('Đơn hàng đang chờ thanh toán'), findsNothing);
    });

    testWidgets('a failure creating the link is shown in Vietnamese and the order stays payable', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'))..payosErrorCode = 'PAYOS_CREATE_LINK_FAILED';
      await _pump(tester, backend);
      await _drainPolls(tester);

      await _tapButton(tester, 'Tiến hành thanh toán');
      await tester.pumpAndSettle();

      expect(backend.payosLinks, hasLength(1));
      expect(find.text('Không tạo được liên kết thanh toán, vui lòng thử lại.'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Tiến hành thanh toán'), findsOneWidget);
    });

    testWidgets('"Kiểm tra lại" reads the order again', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'));
      await _pump(tester, backend);
      await _drainPolls(tester);
      final before = backend.gets.length;

      await _tapButton(tester, 'Kiểm tra lại');
      await _drainPolls(tester);

      expect(backend.gets.length, greaterThan(before));
    });

    testWidgets('coming back to the app re-checks an unpaid order', (tester) async {
      final backend = _Backend(_json(status: 'AWAITING_PAYMENT', method: 'PAYOS'));
      await _pump(tester, backend);
      await _drainPolls(tester);
      final before = backend.gets.length;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _drainPolls(tester);

      expect(backend.gets.length, greaterThan(before));
    });

    testWidgets('coming back to the app does nothing for an order that is not awaiting payment', (tester) async {
      final backend = _Backend(_json(status: 'PENDING', method: 'COD'));
      await _pump(tester, backend);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await _drainPolls(tester);

      expect(backend.gets, hasLength(1));
    });
  });

  group('cancelling', () {
    testWidgets('an order with a voucher asks first, and "Giữ đơn" cancels nothing', (tester) async {
      final backend = _Backend(_json(voucherCode: 'SALE10'));
      await _pump(tester, backend);

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();

      expect(find.textContaining('SALE10 sẽ được hoàn lại'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Giữ đơn'));
      await tester.pumpAndSettle();

      expect(backend.cancels, isEmpty);
      expect(find.widgetWithText(ElevatedButton, 'Hủy đơn hàng'), findsOneWidget);
    });

    testWidgets('confirming cancels the order and says the voucher was returned', (tester) async {
      final backend = _Backend(_json(voucherCode: 'SALE10'))..cancelResponse = _json(status: 'CANCELLED', voucherCode: 'SALE10');
      await _pump(tester, backend);

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Hủy đơn'));
      await tester.pumpAndSettle();

      expect(backend.cancels, hasLength(1));
      expect(find.text('Đã hủy đơn hàng. Mã giảm giá SALE10 đã được hoàn lại.'), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Hủy đơn hàng'), findsNothing);
      expect(find.text('Mã giảm giá SALE10 đã được hoàn lại.'), findsOneWidget, reason: 'persistent note on the cancelled order');
    });

    testWidgets('a plain COD order without a voucher cancels straight away, no dialog', (tester) async {
      final backend = _Backend(_json())..cancelResponse = _json(status: 'CANCELLED');
      await _pump(tester, backend);

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(backend.cancels, hasLength(1));
      expect(find.text('Đã hủy đơn hàng.'), findsOneWidget);
    });

    testWidgets('a paid PAYOS order warns that the refund is not automatic', (tester) async {
      final backend = _Backend(_json(status: 'CONFIRMED', method: 'PAYOS'));
      await _pump(tester, backend);

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();

      expect(find.textContaining('không hoàn tự động'), findsOneWidget);
      expect(backend.cancels, isEmpty, reason: 'nothing sent until confirmed');
    });

    testWidgets('a cancel the backend refuses shows its message and keeps the order', (tester) async {
      final backend = _Backend(_json())..cancelErrorCode = 'ORDER_CANNOT_CANCEL';
      await _pump(tester, backend);

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();

      expect(find.text('Đơn hàng đã chuyển sang bước giao hàng nên không thể hủy.'), findsOneWidget);
      expect(find.textContaining('DioException'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, 'Hủy đơn hàng'), findsOneWidget);
    });
  });

  group('confirming receipt', () {
    testWidgets('is not offered while the order is still shipping', (tester) async {
      await _pump(tester, _Backend(_json(status: 'SHIPPING')));

      expect(find.widgetWithText(ElevatedButton, 'Xác nhận đã nhận hàng'), findsNothing);
    });

    testWidgets('is offered once delivered', (tester) async {
      await _pump(tester, _Backend(_json(status: 'DELIVERED')));
      await tester.scrollUntilVisible(
        find.widgetWithText(ElevatedButton, 'Xác nhận đã nhận hàng'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.widgetWithText(ElevatedButton, 'Xác nhận đã nhận hàng'), findsOneWidget);
    });
  });

  group('order history timeline', () {
    testWidgets('lists entries newest first in customer wording', (tester) async {
      final backend = _Backend(_json(status: 'DELIVERED'))
        ..history = [
          {'action': 'CREATED', 'fromStatus': null, 'toStatus': 'PENDING', 'actorType': 'STAFF', 'note': 'Nhân viên tạo đơn hộ khách', 'createdAt': '2026-12-01T10:00:00'},
          {'action': 'STATUS_CHANGED', 'fromStatus': 'SHIPPING', 'toStatus': 'DELIVERED', 'actorType': 'SYSTEM', 'note': 'Đồng bộ từ đơn vị vận chuyển', 'createdAt': '2026-12-03T15:30:00'},
          // The backend records CONFIRMED here although the order stays DELIVERED.
          {'action': 'RECEIVED_CONFIRMED', 'fromStatus': 'DELIVERED', 'toStatus': 'CONFIRMED', 'actorType': 'CUSTOMER', 'note': null, 'createdAt': '2026-12-03T18:00:00'},
        ];
      await _pump(tester, backend);
      await _openHistory(tester);

      expect(find.text('Lịch sử đơn hàng'), findsOneWidget);
      expect(find.text('Nhân viên tạo đơn hộ bạn'), findsOneWidget);
      expect(find.text('Đồng bộ từ đơn vị vận chuyển'), findsNothing, reason: 'internal note restating the headline');
      expect(find.text('Cửa hàng đã xác nhận đơn'), findsNothing, reason: 'received-confirmed must not read its toStatus');
      final latest = tester.getTopLeft(find.text('Bạn đã xác nhận đã nhận hàng')).dy;
      final delivered = tester.getTopLeft(find.text('Giao hàng thành công')).dy;
      final created = tester.getTopLeft(find.text('Đặt hàng thành công')).dy;
      expect(latest < delivered && delivered < created, isTrue);
      expect(find.text('18:00 03/12/2026'), findsOneWidget);
    });

    testWidgets('a cancel entry shows who cancelled and why', (tester) async {
      final backend = _Backend(_json(status: 'CANCELLED'))
        ..history = [
          {'action': 'CREATED', 'toStatus': 'PENDING', 'actorType': 'CUSTOMER', 'createdAt': '2026-12-01T10:00:00'},
          {'action': 'CANCELLED', 'fromStatus': 'PENDING', 'toStatus': 'CANCELLED', 'actorType': 'STAFF', 'note': 'Hết hàng', 'createdAt': '2026-12-01T11:00:00'},
        ];
      await _pump(tester, backend);
      await _openHistory(tester);

      expect(find.text('Cửa hàng đã hủy đơn hàng'), findsOneWidget);
      expect(find.text('Lý do: Hết hàng'), findsOneWidget);
    });

    testWidgets('a history failure only affects the timeline and can be retried', (tester) async {
      final backend = _Backend(_json())..historyFails = true;
      await _pump(tester, backend);
      await _openHistory(tester);

      expect(find.text('ORD-001'), findsOneWidget, reason: 'the order itself still shows');
      expect(find.text('Không tải được lịch sử đơn hàng.'), findsOneWidget);

      backend
        ..historyFails = false
        ..history = [
          {'action': 'CREATED', 'toStatus': 'PENDING', 'actorType': 'CUSTOMER', 'createdAt': '2026-12-01T10:00:00'},
        ];
      final retry = find.widgetWithText(TextButton, 'Thử lại');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.pumpAndSettle();

      expect(find.text('Không tải được lịch sử đơn hàng.'), findsNothing);
      expect(find.text('Đặt hàng thành công'), findsOneWidget);
    });

    testWidgets('cancelling reloads the timeline', (tester) async {
      final backend = _Backend(_json())..cancelResponse = _json(status: 'CANCELLED');
      await _pump(tester, backend);
      backend.history = [
        {'action': 'CANCELLED', 'fromStatus': 'PENDING', 'toStatus': 'CANCELLED', 'actorType': 'CUSTOMER', 'createdAt': '2026-12-01T11:00:00'},
      ];

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();

      await _openHistory(tester);
      expect(find.text('Bạn đã hủy đơn hàng'), findsOneWidget);
    });
  });

  group('support', () {
    testWidgets('a cancelled paid order offers a refund, without asking the BE for other statuses', (tester) async {
      final backend = _Backend(_json(status: 'CANCELLED', method: 'PAYOS'))..refundable = true;
      await _pump(tester, backend);
      expect(find.widgetWithText(ElevatedButton, 'Yêu cầu hoàn tiền'), findsOneWidget);

      final delivered = _Backend(_json(status: 'DELIVERED'))..refundable = true;
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, delivered);
      expect(delivered.adapter.to(_eligibilityPath), isEmpty);
      expect(find.widgetWithText(ElevatedButton, 'Yêu cầu hoàn tiền'), findsNothing);
    });

    testWidgets('cancelling a paid order brings up the refund button', (tester) async {
      final backend = _Backend(_json(status: 'CONFIRMED', method: 'PAYOS'))
        ..cancelResponse = _json(status: 'CANCELLED', method: 'PAYOS')
        ..refundable = true;
      await _pump(tester, backend);

      await _tapButton(tester, 'Hủy đơn hàng');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Hủy đơn'));
      await tester.pumpAndSettle();

      expect(find.textContaining('yêu cầu hoàn tiền ở đầu trang'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Trạng thái'), -200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ElevatedButton, 'Yêu cầu hoàn tiền'), findsOneWidget);
    });

    testWidgets('shows a rejected refund with its reason', (tester) async {
      final backend = _Backend(_json(status: 'CANCELLED', method: 'PAYOS'))
        ..supportRequests = [
          {
            'id': 's-1',
            'type': 'REFUND',
            'reason': 'CANCELLED_PAID',
            'status': 'REJECTED',
            'bankName': 'ACB',
            'accountNumber': '0123456789',
            'refundAmount': 295000,
            'rejectReason': 'Sai tên chủ tài khoản',
            'createdAt': '2026-12-12T09:00:00',
          },
        ];
      await _pump(tester, backend);

      expect(find.text('Bị từ chối'), findsOneWidget);
      expect(find.text('Lý do từ chối: Sai tên chủ tài khoản'), findsOneWidget);
      expect(find.text('Tài khoản nhận: ACB •••6789'), findsOneWidget);
    });

    testWidgets('says why a missing-item request is open again', (tester) async {
      final backend = _Backend(_json(status: 'DELIVERED'))
        ..supportRequests = [
          {
            'id': 's-1',
            'type': 'COMPLAINT',
            'reason': 'MISSING_ITEM',
            'status': 'IN_PROGRESS',
            'cause': 'LOST',
            'createdAt': '2026-12-12T09:00:00',
          },
        ];
      await _pump(tester, backend);
      final note = find.textContaining('Đơn giao bù trước đã bị hủy');
      await tester.scrollUntilVisible(note, 200, scrollable: find.byType(Scrollable).first);
      expect(note, findsOneWidget);
    });

    testWidgets('a failed load offers no button, only a reload', (tester) async {
      final backend = _Backend(_json(status: 'CANCELLED', method: 'PAYOS'))
        ..refundable = true
        ..supportFails = true;
      await _pump(tester, backend);
      expect(find.widgetWithText(ElevatedButton, 'Yêu cầu hoàn tiền'), findsNothing);

      backend.supportFails = false;
      await tester.tap(find.widgetWithText(TextButton, 'Tải lại'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ElevatedButton, 'Yêu cầu hoàn tiền'), findsOneWidget);
    });

    testWidgets('a replacement order is labelled and cannot be cancelled', (tester) async {
      final json = _json()
        ..addAll({'type': 'REPLACEMENT', 'originalOrderId': 'o-0', 'productsPrice': 0, 'shippingFee': 0, 'total': 0})
        ..['items'] = [
          {'id': 'i', 'productId': 'p', 'productUnitId': 'u', 'productName': 'Bột mì', 'unitName': '1kg', 'quantity': 1, 'unitPrice': 0, 'lineTotal': 0},
        ];
      await _pump(tester, _Backend(json));

      expect(find.text('Đơn giao bù'), findsOneWidget);
      expect(find.text('Xem đơn gốc'), findsOneWidget);
      expect(find.text('Hủy đơn hàng', skipOffstage: false), findsNothing);
    });
  });

  testWidgets('a returned order shows a notice instead of the delivery stepper, and no actions', (tester) async {
    await _pump(tester, _Backend(_json(status: 'RETURNED')));

    expect(find.text('Đã hoàn hàng'), findsOneWidget);
    expect(find.text('Đơn hàng đã được hoàn về cửa hàng.'), findsOneWidget);
    expect(find.byType(StepperAnimated), findsNothing);
    expect(find.text('Hủy đơn hàng', skipOffstage: false), findsNothing);
    expect(find.text('Xác nhận đã nhận hàng', skipOffstage: false), findsNothing);
  });

  testWidgets('a load failure shows a Vietnamese message with retry, never a raw exception', (tester) async {
    final adapter = FakeHttpAdapter((_) => apiError('ORDER_NOT_FOUND', status: 404));
    final dio = fakeDio(adapter);
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerOrderDetailScreen(orderId: 'o-1', orderService: OrderService(dio: dio), paymentService: PaymentService(dio: dio)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy đơn hàng.'), findsOneWidget);
    expect(find.textContaining('DioException'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, 'Thử lại'), findsOneWidget);
  });
}
