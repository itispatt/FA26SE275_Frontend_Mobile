import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/orders/domain/entities/order.dart';
import 'package:fa26se275_mobile/features/orders/domain/entities/order_history.dart';
import 'package:fa26se275_mobile/features/orders/presentation/order_texts.dart';

Order _order({
  OrderStatus status = OrderStatus.pending,
  OrderPaymentMethod method = OrderPaymentMethod.cod,
  String? voucherCode,
}) => Order(
  id: 'o-1',
  code: 'ORD-001',
  status: status,
  paymentMethod: method,
  createdAt: DateTime(2026, 12, 1),
  items: const [],
  productsPrice: 300000,
  shippingFee: 25000,
  total: 295000,
  voucherCode: voucherCode,
  voucherDiscountAmount: voucherCode == null ? 0 : 30000,
);

void main() {
  group('Order.canPayAgain', () {
    test('is true only for a PAYOS order awaiting payment', () {
      expect(_order(status: OrderStatus.awaitingPayment, method: OrderPaymentMethod.payos).canPayAgain, isTrue);
    });

    test('is false once paid, cancelled, or for a COD order', () {
      expect(_order(status: OrderStatus.pending, method: OrderPaymentMethod.payos).canPayAgain, isFalse);
      expect(_order(status: OrderStatus.cancelled, method: OrderPaymentMethod.payos).canPayAgain, isFalse);
      expect(_order(status: OrderStatus.awaitingPayment, method: OrderPaymentMethod.cod).canPayAgain, isFalse);
    });
  });

  group('Order.isPaidOnline', () {
    test('is true for a PAYOS order past AWAITING_PAYMENT', () {
      for (final status in [OrderStatus.pending, OrderStatus.confirmed, OrderStatus.shipping, OrderStatus.delivered]) {
        expect(_order(status: status, method: OrderPaymentMethod.payos).isPaidOnline, isTrue, reason: status.name);
      }
    });

    test('is false while unpaid, once cancelled, and for COD', () {
      expect(_order(status: OrderStatus.awaitingPayment, method: OrderPaymentMethod.payos).isPaidOnline, isFalse);
      expect(_order(status: OrderStatus.cancelled, method: OrderPaymentMethod.payos).isPaidOnline, isFalse);
      expect(_order(status: OrderStatus.confirmed, method: OrderPaymentMethod.cod).isPaidOnline, isFalse);
    });
  });

  group('cancelConfirmationMessage', () {
    test('a plain COD order without a voucher needs no confirmation', () {
      expect(cancelConfirmationMessage(_order()), isNull);
    });

    test('an unpaid PAYOS order without a voucher needs no confirmation', () {
      expect(cancelConfirmationMessage(_order(status: OrderStatus.awaitingPayment, method: OrderPaymentMethod.payos)), isNull);
    });

    test('an order with a voucher says the voucher is given back', () {
      final message = cancelConfirmationMessage(_order(voucherCode: 'SALE10'))!;

      expect(message, contains('ORD-001'));
      expect(message, contains('SALE10'));
      expect(message, contains('hoàn lại'));
      expect(message, isNot(contains('PayOS')));
    });

    test('a paid PAYOS order warns that the refund is not automatic', () {
      final message = cancelConfirmationMessage(_order(status: OrderStatus.confirmed, method: OrderPaymentMethod.payos))!;

      expect(message, contains('PayOS'));
      expect(message, contains('không hoàn tự động'));
      expect(message, contains('gửi yêu cầu hoàn tiền'));
      expect(message, isNot(contains('Mã giảm giá')));
    });

    test('a paid PAYOS order with a voucher mentions both', () {
      final message = cancelConfirmationMessage(_order(status: OrderStatus.pending, method: OrderPaymentMethod.payos, voucherCode: 'SALE10'))!;

      expect(message, contains('SALE10'));
      expect(message, contains('PayOS'));
    });
  });

  group('orderHistoryTitle', () {
    test('a change to RETURNED says the order went back to the shop', () {
      final entry = OrderHistoryEntry(
        action: OrderHistoryAction.statusChanged,
        actor: OrderActor.system,
        fromStatus: OrderStatus.shipping,
        toStatus: OrderStatus.returned,
        createdAt: DateTime(2026, 12, 12),
      );

      expect(orderHistoryTitle(entry), 'Đơn hàng đã được hoàn về cửa hàng');
    });
  });

  group('cancelSuccessMessage', () {
    test('mentions the refunded voucher when there was one', () {
      expect(cancelSuccessMessage(_order(status: OrderStatus.cancelled, voucherCode: 'SALE10')), 'Đã hủy đơn hàng. Mã giảm giá SALE10 đã được hoàn lại.');
    });

    test('is plain without a voucher', () {
      expect(cancelSuccessMessage(_order(status: OrderStatus.cancelled)), 'Đã hủy đơn hàng.');
    });
  });
}
