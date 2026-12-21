import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/orders/data/models/create_order_dto.dart';
import 'package:fa26se275_mobile/features/orders/data/models/order_model.dart';
import 'package:fa26se275_mobile/features/orders/domain/entities/order.dart';

Map<String, dynamic> _orderJson({Map<String, dynamic> overrides = const {}}) => {
  'id': 'o-1',
  'code': 'ORD-001',
  'status': 'PENDING',
  'paymentMethod': 'COD',
  'createdAt': '2026-12-01T10:00:00',
  'productsPrice': 300000,
  'shippingFee': 25000,
  'total': 295000,
  'items': [],
  ...overrides,
};

Order _order({OrderStatus status = OrderStatus.delivered, DateTime? receivedConfirmedAt}) => OrderModel.fromJson(
  _orderJson(
    overrides: {
      'status': {
        OrderStatus.awaitingPayment: 'AWAITING_PAYMENT',
        OrderStatus.pending: 'PENDING',
        OrderStatus.confirmed: 'CONFIRMED',
        OrderStatus.readyToShip: 'READY_TO_SHIP',
        OrderStatus.shipping: 'SHIPPING',
        OrderStatus.delivered: 'DELIVERED',
        OrderStatus.returned: 'RETURNED',
        OrderStatus.cancelled: 'CANCELLED',
      }[status],
      if (receivedConfirmedAt != null) 'receivedConfirmedAt': receivedConfirmedAt.toIso8601String(),
    },
  ),
).toEntity();

const _dtoItems = [CreateOrderItemDTO(productUnitId: 'unit-1', quantity: 1)];

CreateOrderDTO _dto({String? voucherCode}) => CreateOrderDTO(
  items: _dtoItems,
  paymentMethod: 'COD',
  receiverName: 'An',
  receiverPhone: '0900000000',
  provinceCode: '01',
  districtCode: '001',
  wardCode: '00001',
  addressDetail: '1 Đường A',
  fullAddress: '1 Đường A, P1, Q1, TP',
  shippingRateId: 'rate-1',
  voucherCode: voucherCode,
);

void main() {
  group('OrderModel voucher fields', () {
    test('parses voucherCode and voucherDiscountAmount from OrderResponse', () {
      final order = OrderModel.fromJson(_orderJson(overrides: {'voucherCode': 'SALE10', 'voucherDiscountAmount': 30000})).toEntity();

      expect(order.voucherCode, 'SALE10');
      expect(order.voucherDiscountAmount, 30000);
      expect(order.hasVoucher, isTrue);
    });

    test('an order without a voucher has no code and a 0 discount', () {
      final order = OrderModel.fromJson(_orderJson(overrides: {'voucherCode': null, 'voucherDiscountAmount': null})).toEntity();

      expect(order.voucherCode, isNull);
      expect(order.voucherDiscountAmount, 0);
      expect(order.hasVoucher, isFalse);
    });

    test('an older response missing both fields still parses', () {
      final order = OrderModel.fromJson(_orderJson()).toEntity();

      expect(order.hasVoucher, isFalse);
      expect(order.voucherDiscountAmount, 0);
    });

    test('an empty voucherCode does not count as a voucher', () {
      expect(OrderModel.fromJson(_orderJson(overrides: {'voucherCode': ''})).toEntity().hasVoucher, isFalse);
    });

    test('keeps total exactly as the backend sent it', () {
      final order = OrderModel.fromJson(_orderJson(overrides: {'voucherCode': 'SALE10', 'voucherDiscountAmount': 30000, 'total': 295000})).toEntity();

      expect(order.total, 295000);
      expect(order.productsPrice, 300000);
      expect(order.shippingFee, 25000);
    });
  });

  group('replacement order', () {
    Map<String, dynamic> line(num price) => {'id': 'line-1', 'productId': 'p', 'quantity': 1, 'unitPrice': price, 'lineTotal': price};

    test('is told by its type and links to the original order', () {
      final order = OrderModel.fromJson(
        _orderJson(
          overrides: {
            'type': 'REPLACEMENT',
            'originalOrderId': 'order-0',
            'productsPrice': 0,
            'shippingFee': 0,
            'total': 0,
            'items': [line(0)],
          },
        ),
      ).toEntity();

      expect(order.isReplacement, isTrue);
      expect(order.originalOrderId, 'order-0');
      expect(order.canCancel, isFalse, reason: 'PENDING, but the BE answers ORDER_CANNOT_CANCEL');
      expect(order.items.single.id, 'line-1');
    });

    test('is never a normal order, not even a free one', () {
      final order = OrderModel.fromJson(
        _orderJson(overrides: {'type': 'NORMAL', 'originalOrderId': null, 'productsPrice': 0, 'total': 0, 'items': [line(0)]}),
      ).toEntity();

      expect(order.isReplacement, isFalse);
      expect(order.originalOrderId, isNull);
      expect(order.canCancel, isTrue);
    });

    test('in a list row is told by a 0đ COD total', () {
      expect(OrderSummaryModel.fromJson(_orderJson(overrides: {'total': 0})).isReplacement, isTrue);
      expect(OrderSummaryModel.fromJson(_orderJson()).isReplacement, isFalse);
    });
  });

  group('OrderStatus.returned', () {
    test('RETURNED is parsed as returned, not as the PENDING fallback', () {
      expect(OrderModel.fromJson(_orderJson(overrides: {'status': 'RETURNED'})).toEntity().status, OrderStatus.returned);
      expect(OrderSummaryModel.fromJson(_orderJson(overrides: {'status': 'RETURNED'})).status, OrderStatus.returned);
    });

    test('a returned order can no longer be cancelled', () {
      expect(OrderStatus.returned.isCancellable, isFalse);
    });
  });

  group('Order.canConfirmReceived', () {
    test('is true only for a DELIVERED order not yet confirmed', () {
      expect(_order(status: OrderStatus.delivered).canConfirmReceived, isTrue);
    });

    test('is false while the order is still SHIPPING (backend would answer ORDER_NOT_DELIVERED)', () {
      expect(_order(status: OrderStatus.shipping).canConfirmReceived, isFalse);
    });

    test('is false once receipt was already confirmed', () {
      expect(_order(status: OrderStatus.delivered, receivedConfirmedAt: DateTime(2026, 12, 5)).canConfirmReceived, isFalse);
    });

    test('is false for every status before delivery, for returned and for cancelled', () {
      for (final status in [
        OrderStatus.awaitingPayment,
        OrderStatus.pending,
        OrderStatus.confirmed,
        OrderStatus.readyToShip,
        OrderStatus.returned,
        OrderStatus.cancelled,
      ]) {
        expect(_order(status: status).canConfirmReceived, isFalse, reason: status.name);
      }
    });
  });

  group('CreateOrderDTO.toJson voucherCode', () {
    test('includes the trimmed voucherCode when one is applied', () {
      expect(_dto(voucherCode: ' SALE10 ').toJson()['voucherCode'], 'SALE10');
    });

    test('omits voucherCode when it is null', () {
      expect(_dto().toJson().containsKey('voucherCode'), isFalse);
    });

    test('omits voucherCode when it is empty or blank rather than sending ""', () {
      expect(_dto(voucherCode: '').toJson().containsKey('voucherCode'), isFalse);
      expect(_dto(voucherCode: '   ').toJson().containsKey('voucherCode'), isFalse);
    });

    test('still sends every required field', () {
      final json = _dto(voucherCode: 'SALE10').toJson();

      for (final key in [
        'items',
        'paymentMethod',
        'receiverName',
        'receiverPhone',
        'provinceCode',
        'districtCode',
        'wardCode',
        'addressDetail',
        'fullAddress',
        'shippingRateId',
      ]) {
        expect(json.containsKey(key), isTrue, reason: key);
      }
      expect(json['items'], [
        {'productUnitId': 'unit-1', 'quantity': 1},
      ]);
    });
  });
}
