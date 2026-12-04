import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/order_service.dart';
import 'package:fa26se275_mobile/core/api/voucher_service.dart';
import 'package:fa26se275_mobile/core/network/api_error_messages.dart';
import 'package:fa26se275_mobile/features/cart/data/datasources/checkout_pricing_controller.dart';
import 'package:fa26se275_mobile/features/orders/data/models/create_order_dto.dart';

import 'helpers/fake_dio.dart';

const _validate = '/api/v1/vouchers/validate';
const _preview = '/api/v1/orders/preview-points';

const _items = [CreateOrderItemDTO(productUnitId: 'unit-1', quantity: 2)];

Map<String, dynamic> _previewJson(String code, {double discount = 30000}) => {
  'voucherId': 'id-$code',
  'code': code,
  'name': 'Voucher $code',
  'discountType': 'PERCENT',
  'discountValue': 10,
  'orderValue': 300000,
  'discountAmount': discount,
  'amountAfterVoucher': 300000 - discount,
};

CheckoutPricingController _controller(FakeHttpAdapter adapter, {List<CreateOrderItemDTO> items = _items}) {
  final dio = fakeDio(adapter);
  return CheckoutPricingController(items: items, voucherService: VoucherService(dio: dio), orderService: OrderService(dio: dio));
}

/// Answers `/vouchers/validate` with [validCodes] accepted and anything else
/// rejected as `VOUCHER_EXPIRED`; `/orders/preview-points` gives 27 points
/// with a voucher and 30 without.
ResponseBody _defaultBackend(RequestOptions o, {Set<String> validCodes = const {'SALE10'}}) {
  final body = o.data as Map;
  if (o.path == _validate) {
    final code = body['voucherCode'] as String;
    return validCodes.contains(code) ? apiOk(_previewJson(code)) : apiError('VOUCHER_EXPIRED');
  }
  if (o.path == _preview) {
    return body.containsKey('voucherCode')
        ? apiOk({'expectedPoints': 27, 'pointBase': 270000})
        : apiOk({'expectedPoints': 30, 'pointBase': 300000});
  }
  return apiError('NOT_FOUND', status: 404);
}

void main() {
  group('checkoutTotal', () {
    test('goods minus voucher plus shipping', () {
      expect(checkoutTotal(subtotal: 300000, voucherDiscount: 30000, shippingFee: 25000), 295000);
    });

    test('without a voucher it is goods plus shipping', () {
      expect(checkoutTotal(subtotal: 300000, voucherDiscount: 0, shippingFee: 25000), 325000);
    });

    test('a voucher bigger than the goods leaves only the shipping fee, never negative', () {
      expect(checkoutTotal(subtotal: 120000, voucherDiscount: 500000, shippingFee: 25000), 25000);
    });

    test('a voucher exactly covering the goods leaves only the shipping fee', () {
      expect(checkoutTotal(subtotal: 120000, voucherDiscount: 120000, shippingFee: 25000), 25000);
    });

    test('shipping not chosen yet counts as 0', () {
      expect(checkoutTotal(subtotal: 300000, voucherDiscount: 30000, shippingFee: 0), 270000);
    });
  });

  group('loadPoints', () {
    test('asks for points without a voucherCode and stores the answer', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter);

      await c.loadPoints();

      expect(adapter.to(_preview), hasLength(1));
      expect((adapter.to(_preview).single.data as Map).containsKey('voucherCode'), isFalse);
      expect(c.points!.expectedPoints, 30);
      expect(c.points!.pointBase, 300000);
      expect(c.isLoadingPoints, isFalse);
      expect(c.pointsFailed, isFalse);
    });

    test('is loading while the request is in flight', () async {
      final gate = Completer<ResponseBody>();
      final c = _controller(FakeHttpAdapter.async((_) => gate.future));

      final pending = c.loadPoints();
      expect(c.isLoadingPoints, isTrue);

      gate.complete(apiOk({'expectedPoints': 5, 'pointBase': 50000}));
      await pending;
      expect(c.isLoadingPoints, isFalse);
      expect(c.points!.expectedPoints, 5);
    });

    test('notifies listeners', () async {
      final c = _controller(FakeHttpAdapter(_defaultBackend));
      var notified = 0;
      c.addListener(() => notified++);

      await c.loadPoints();

      expect(notified, greaterThanOrEqualTo(2)); // loading -> loaded
    });

    test('a failed request leaves no points and flags the failure', () async {
      final c = _controller(FakeHttpAdapter((_) => apiError('SOMETHING', status: 500)));

      await c.loadPoints();

      expect(c.points, isNull);
      expect(c.pointsFailed, isTrue);
      expect(c.isLoadingPoints, isFalse);
    });

    test('with no order lines it sends nothing', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter, items: const []);

      await c.loadPoints();

      expect(adapter.requests, isEmpty);
      expect(c.points, isNull);
    });
  });

  group('applyVoucher', () {
    test('validates the trimmed code, applies it and reloads the points with that code', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter);

      final error = await c.applyVoucher('  SALE10 ');

      expect(error, isNull);
      expect((adapter.to(_validate).single.data as Map)['voucherCode'], 'SALE10');
      expect(c.hasVoucher, isTrue);
      expect(c.voucherCode, 'SALE10');
      expect(c.voucherDiscount, 30000);
      expect((adapter.to(_preview).single.data as Map)['voucherCode'], 'SALE10');
      expect(c.points!.expectedPoints, 27);
      expect(c.points!.pointBase, 270000);
    });

    test('a rejected code returns its Vietnamese message and applies nothing', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter);

      final error = await c.applyVoucher('OLD');

      expect(error, apiErrorMessage(DioException(requestOptions: RequestOptions(), response: Response(requestOptions: RequestOptions(), data: {'code': 'VOUCHER_EXPIRED'}))));
      expect(error, contains('hết hạn'));
      expect(c.hasVoucher, isFalse);
      expect(c.voucherCode, isNull);
      expect(c.voucherDiscount, 0);
      expect(adapter.to(_preview), isEmpty, reason: 'no points request for a voucher that was refused');
    });

    test('a rejected code keeps the voucher that was already applied', () async {
      final c = _controller(FakeHttpAdapter(_defaultBackend));
      await c.applyVoucher('SALE10');

      final error = await c.applyVoucher('OLD');

      expect(error, isNotNull);
      expect(c.voucherCode, 'SALE10');
      expect(c.voucherDiscount, 30000);
    });

    test('a blank code is refused without a request', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter);

      expect(await c.applyVoucher(''), isNotNull);
      expect(await c.applyVoucher('   '), isNotNull);
      expect(adapter.requests, isEmpty);
    });

    test('with no order lines it refuses without a request', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter, items: const []);

      expect(await c.applyVoucher('SALE10'), isNotNull);
      expect(adapter.requests, isEmpty);
    });

    test('isApplying is true during validation and a second apply is refused', () async {
      final gate = Completer<ResponseBody>();
      final adapter = FakeHttpAdapter.async((o) => o.path == _validate ? gate.future : Future.value(_defaultBackend(o)));
      final c = _controller(adapter);

      final first = c.applyVoucher('SALE10');
      expect(c.isApplying, isTrue);
      expect(await c.applyVoucher('SALE10'), isNotNull);
      await pumpEventQueue(); // let the first request actually reach the adapter
      expect(adapter.to(_validate), hasLength(1));

      gate.complete(apiOk(_previewJson('SALE10')));
      expect(await first, isNull);
      expect(c.isApplying, isFalse);
    });

    test('points failing after a successful validate keeps the voucher', () async {
      final adapter = FakeHttpAdapter((o) => o.path == _validate ? apiOk(_previewJson('SALE10')) : apiError('X', status: 500));
      final c = _controller(adapter);

      final error = await c.applyVoucher('SALE10');

      expect(error, isNull, reason: 'the voucher itself was accepted');
      expect(c.voucherCode, 'SALE10');
      expect(c.points, isNull);
      expect(c.pointsFailed, isTrue);
    });

    test('a voucher covering the whole goods total shows 0 points', () async {
      final adapter = FakeHttpAdapter((o) {
        if (o.path == _validate) return apiOk(_previewJson('BIG', discount: 300000));
        return apiOk({'expectedPoints': 0, 'pointBase': 0});
      });
      final c = _controller(adapter);

      await c.applyVoucher('BIG');

      expect(c.voucherDiscount, 300000);
      expect(c.points!.expectedPoints, 0);
      expect(checkoutTotal(subtotal: 300000, voucherDiscount: c.voucherDiscount, shippingFee: 25000), 25000);
    });
  });

  group('removeVoucher', () {
    test('clears the voucher and reloads points without a voucherCode, without calling /validate', () async {
      final adapter = FakeHttpAdapter(_defaultBackend);
      final c = _controller(adapter);
      await c.applyVoucher('SALE10');
      final validateCalls = adapter.to(_validate).length;

      await c.removeVoucher();

      expect(c.hasVoucher, isFalse);
      expect(c.voucherCode, isNull);
      expect(c.voucherDiscount, 0);
      expect(adapter.to(_validate), hasLength(validateCalls));
      expect((adapter.last.data as Map).containsKey('voucherCode'), isFalse);
      expect(c.points!.expectedPoints, 30);
    });

    test('works when no voucher was applied', () async {
      final c = _controller(FakeHttpAdapter(_defaultBackend));
      await c.removeVoucher();
      expect(c.hasVoucher, isFalse);
      expect(c.points!.expectedPoints, 30);
    });
  });

  group('out-of-order responses', () {
    test('a slow points reply for the old voucher cannot overwrite the newer one', () async {
      final staleGate = Completer<ResponseBody>();
      final adapter = FakeHttpAdapter.async((o) {
        final body = o.data as Map;
        // The first points request (opening the screen, no voucher) stalls.
        if (o.path == _preview && !body.containsKey('voucherCode')) return staleGate.future;
        return Future.value(_defaultBackend(o));
      });
      final c = _controller(adapter);

      final opening = c.loadPoints(); // stalls
      await c.applyVoucher('SALE10'); // answers first: 27 points
      expect(c.points!.expectedPoints, 27);

      staleGate.complete(apiOk({'expectedPoints': 30, 'pointBase': 300000})); // late, no-voucher answer
      await opening;

      expect(c.points!.expectedPoints, 27, reason: 'the late no-voucher reply must be dropped');
      expect(c.points!.pointBase, 270000);
      expect(c.isLoadingPoints, isFalse);
    });

    test('a slow points reply for a removed voucher cannot overwrite the no-voucher result', () async {
      final slowGate = Completer<ResponseBody>();
      var previewCalls = 0;
      final adapter = FakeHttpAdapter.async((o) {
        if (o.path == _preview) {
          previewCalls++;
          final body = o.data as Map;
          // The 2nd points request (right after applying SALE10) stalls.
          if (previewCalls == 2 && body.containsKey('voucherCode')) return slowGate.future;
        }
        return Future.value(_defaultBackend(o));
      });
      final c = _controller(adapter);
      await c.loadPoints(); // call 1: 30 points

      final applying = c.applyVoucher('SALE10'); // validate ok, then points call 2 stalls
      await pumpEventQueue();
      expect(c.hasVoucher, isTrue);
      await c.removeVoucher(); // call 3: no voucher -> 30 points
      expect(c.hasVoucher, isFalse);
      expect(c.points!.expectedPoints, 30);

      slowGate.complete(apiOk({'expectedPoints': 27, 'pointBase': 270000}));
      await applying;

      expect(c.points!.expectedPoints, 30, reason: 'the stale voucher-points reply must be dropped');
    });
  });

  group('removing while a validation is still running', () {
    test('the late /validate reply is discarded instead of re-applying the voucher', () async {
      final gate = Completer<ResponseBody>();
      final adapter = FakeHttpAdapter.async((o) => o.path == _validate ? gate.future : Future.value(_defaultBackend(o)));
      final c = _controller(adapter);

      final applying = c.applyVoucher('SALE10');
      await pumpEventQueue();
      await c.removeVoucher();

      gate.complete(apiOk(_previewJson('SALE10')));
      await applying;

      expect(c.hasVoucher, isFalse);
      expect(c.voucherDiscount, 0);
      expect(c.isApplying, isFalse);
      expect(adapter.to(_preview).where((r) => (r.data as Map).containsKey('voucherCode')), isEmpty);
    });
  });

  group('dispose', () {
    test('a reply arriving after dispose does not throw', () async {
      final gate = Completer<ResponseBody>();
      final c = _controller(FakeHttpAdapter.async((_) => gate.future));

      final pending = c.loadPoints();
      c.dispose();
      gate.complete(apiOk({'expectedPoints': 5, 'pointBase': 50000}));

      await expectLater(pending, completes);
    });

    test('a validation finishing after dispose does not throw', () async {
      final gate = Completer<ResponseBody>();
      final c = _controller(FakeHttpAdapter.async((o) => o.path == _validate ? gate.future : Future.value(_defaultBackend(o))));

      final pending = c.applyVoucher('SALE10');
      c.dispose();
      gate.complete(apiOk(_previewJson('SALE10')));

      await expectLater(pending, completes);
    });
  });
}
