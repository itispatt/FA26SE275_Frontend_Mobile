import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/order_service.dart';
import 'package:fa26se275_mobile/core/network/api_error.dart';
import 'package:fa26se275_mobile/features/orders/data/models/create_order_dto.dart';

import 'helpers/fake_dio.dart';

const _items = [
  CreateOrderItemDTO(productUnitId: 'unit-1', quantity: 2),
  CreateOrderItemDTO(productUnitId: 'unit-2', quantity: 1),
];

final _itemsJson = [
  {'productUnitId': 'unit-1', 'quantity': 2},
  {'productUnitId': 'unit-2', 'quantity': 1},
];

FakeHttpAdapter _ok() => FakeHttpAdapter((_) => apiOk({'expectedPoints': 27, 'pointBase': 270000}));

void main() {
  group('OrderService.previewPoints', () {
    test('POSTs to /orders/preview-points and parses expectedPoints and pointBase', () async {
      final adapter = _ok();
      final points = await OrderService(dio: fakeDio(adapter)).previewPoints(items: _items, voucherCode: 'SALE10');

      expect(adapter.last.method, 'POST');
      expect(adapter.last.path, '/api/v1/orders/preview-points');
      expect(points.expectedPoints, 27);
      expect(points.pointBase, 270000);
    });

    test('sends the trimmed voucher code when there is one', () async {
      final adapter = _ok();
      await OrderService(dio: fakeDio(adapter)).previewPoints(items: _items, voucherCode: ' SALE10 ');

      expect(adapter.last.data, {'items': _itemsJson, 'voucherCode': 'SALE10'});
    });

    test('leaves voucherCode out of the body when it is null', () async {
      final adapter = _ok();
      await OrderService(dio: fakeDio(adapter)).previewPoints(items: _items);

      expect(adapter.last.data, {'items': _itemsJson});
      expect((adapter.last.data as Map).containsKey('voucherCode'), isFalse);
    });

    test('leaves voucherCode out of the body when it is empty or blank', () async {
      final adapter = _ok();
      final service = OrderService(dio: fakeDio(adapter));

      await service.previewPoints(items: _items, voucherCode: '');
      expect((adapter.last.data as Map).containsKey('voucherCode'), isFalse);

      await service.previewPoints(items: _items, voucherCode: '   ');
      expect((adapter.last.data as Map).containsKey('voucherCode'), isFalse);
    });

    test('shows 0 points when the voucher covers the whole goods total', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'expectedPoints': 0, 'pointBase': 0}));
      final points = await OrderService(dio: fakeDio(adapter)).previewPoints(items: _items, voucherCode: 'BIG');

      expect(points.expectedPoints, 0);
      expect(points.pointBase, 0);
    });

    test('passes the backend cap through untouched (no client-side recomputation)', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'expectedPoints': 500, 'pointBase': 99999999}));
      final points = await OrderService(dio: fakeDio(adapter)).previewPoints(items: _items);

      expect(points.expectedPoints, 500);
      expect(points.pointBase, 99999999);
    });

    test('a wrong voucher surfaces as a DioException with its VOUCHER_* code', () async {
      final adapter = FakeHttpAdapter((_) => apiError('VOUCHER_MIN_ORDER_NOT_MET'));

      try {
        await OrderService(dio: fakeDio(adapter)).previewPoints(items: _items, voucherCode: 'X');
        fail('expected a DioException');
      } on DioException catch (e) {
        expect(backendErrorCode(e), 'VOUCHER_MIN_ORDER_NOT_MET');
      }
    });
  });
}
