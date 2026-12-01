import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/payment_service.dart';
import 'package:fa26se275_mobile/core/network/api_error.dart';
import 'package:fa26se275_mobile/features/payments/domain/entities/payos_link.dart';

import 'helpers/fake_dio.dart';

void main() {
  group('PaymentService.createPayosLink', () {
    test('POSTs to /payments/orders/{id}/payos-link and parses the link', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'paymentId': 'pay-1', 'checkoutUrl': 'https://pay.payos.vn/web/abc'}));
      final link = await PaymentService(dio: fakeDio(adapter)).createPayosLink('order-42');

      expect(adapter.last.method, 'POST');
      expect(adapter.last.path, '/api/v1/payments/orders/order-42/payos-link');
      expect(link.paymentId, 'pay-1');
      expect(link.checkoutUrl, 'https://pay.payos.vn/web/abc');
      expect(link.isAlreadyPaid, isFalse);
    });

    test('a null checkoutUrl means the order is already paid', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'paymentId': 'pay-1', 'checkoutUrl': null}));
      final link = await PaymentService(dio: fakeDio(adapter)).createPayosLink('order-42');

      expect(link.checkoutUrl, isNull);
      expect(link.isAlreadyPaid, isTrue);
    });

    test('a missing checkoutUrl field is treated the same as null', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'paymentId': 'pay-1'}));
      final link = await PaymentService(dio: fakeDio(adapter)).createPayosLink('order-42');

      expect(link.isAlreadyPaid, isTrue);
    });

    test('a payment error surfaces as a DioException with its code', () async {
      final adapter = FakeHttpAdapter((_) => apiError('PAYOS_CREATE_LINK_FAILED'));

      try {
        await PaymentService(dio: fakeDio(adapter)).createPayosLink('order-42');
        fail('expected a DioException');
      } on DioException catch (e) {
        expect(backendErrorCode(e), 'PAYOS_CREATE_LINK_FAILED');
      }
    });
  });

  group('PayosLink.isAlreadyPaid', () {
    test('a blank url counts as already paid', () {
      expect(const PayosLink(paymentId: 'p', checkoutUrl: '').isAlreadyPaid, isTrue);
      expect(const PayosLink(paymentId: 'p', checkoutUrl: '   ').isAlreadyPaid, isTrue);
    });

    test('a real url is not already paid', () {
      expect(const PayosLink(paymentId: 'p', checkoutUrl: 'https://pay.payos.vn/x').isAlreadyPaid, isFalse);
    });
  });
}
