import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/api/voucher_service.dart';
import 'package:fa26se275_mobile/core/network/api_error.dart';
import 'package:fa26se275_mobile/features/orders/data/models/create_order_dto.dart';
import 'package:fa26se275_mobile/features/vouchers/domain/entities/voucher.dart';

import 'helpers/fake_dio.dart';

const _items = [CreateOrderItemDTO(productUnitId: 'unit-1', quantity: 2)];

Map<String, dynamic> _voucherJson(String code) => {
  'id': 'id-$code',
  'code': code,
  'name': 'Voucher $code',
  'discountType': 'PERCENT',
  'discountValue': 10,
  'maxDiscountAmount': 50000,
  'minOrderValue': 0,
};

void main() {
  group('VoucherService.getAvailable', () {
    test('calls GET /vouchers/available with page and size, and parses the page', () async {
      final adapter = FakeHttpAdapter(
        (_) => apiOk({
          'content': [_voucherJson('A'), _voucherJson('B')],
          'number': 0,
          'totalPages': 3,
          'totalElements': 45,
        }),
      );
      final page = await VoucherService(dio: fakeDio(adapter)).getAvailable(page: 0, size: 20);

      expect(adapter.last.method, 'GET');
      expect(adapter.last.path, '/api/v1/vouchers/available');
      expect(adapter.last.queryParameters, {'page': 0, 'size': 20});
      expect(page.data.map((v) => v.code), ['A', 'B']);
      expect(page.data.first.discountType, DiscountType.percent);
      expect(page.hasNextPage, isTrue);
      expect(page.totalCount, 45);
    });

    test('hasNextPage is false on the last page', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'content': [_voucherJson('A')], 'number': 2, 'totalPages': 3, 'totalElements': 41}));
      final page = await VoucherService(dio: fakeDio(adapter)).getAvailable(page: 2);

      expect(page.hasNextPage, isFalse);
    });

    test('an empty page yields an empty list', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({'content': [], 'number': 0, 'totalPages': 0, 'totalElements': 0}));
      final page = await VoucherService(dio: fakeDio(adapter)).getAvailable();

      expect(page.data, isEmpty);
      expect(page.hasNextPage, isFalse);
      expect(page.totalCount, 0);
    });
  });

  group('VoucherService.validate', () {
    test('POSTs the trimmed code and the items', () async {
      final adapter = FakeHttpAdapter(
        (_) => apiOk({
          'voucherId': 'v-1',
          'code': 'SALE10',
          'name': 'Giảm 10%',
          'discountType': 'PERCENT',
          'discountValue': 10,
          'orderValue': 300000,
          'discountAmount': 30000,
          'amountAfterVoucher': 270000,
        }),
      );
      final preview = await VoucherService(dio: fakeDio(adapter)).validate(code: '  SALE10 ', items: _items);

      expect(adapter.last.method, 'POST');
      expect(adapter.last.path, '/api/v1/vouchers/validate');
      expect(adapter.last.data, {
        'voucherCode': 'SALE10',
        'items': [
          {'productUnitId': 'unit-1', 'quantity': 2},
        ],
      });
      expect(preview.discountAmount, 30000);
      expect(preview.amountAfterVoucher, 270000);
    });

    test('a blank code is rejected without sending a request', () async {
      final adapter = FakeHttpAdapter((_) => apiOk({}));
      final service = VoucherService(dio: fakeDio(adapter));

      await expectLater(service.validate(code: '', items: _items), throwsArgumentError);
      await expectLater(service.validate(code: '   ', items: _items), throwsArgumentError);
      expect(adapter.requests, isEmpty);
    });

    test('a voucher error surfaces as a DioException carrying the backend code', () async {
      final adapter = FakeHttpAdapter((_) => apiError('VOUCHER_EXPIRED', message: 'Voucher has expired'));

      try {
        await VoucherService(dio: fakeDio(adapter)).validate(code: 'OLD', items: _items);
        fail('expected a DioException');
      } on DioException catch (e) {
        expect(backendErrorCode(e), 'VOUCHER_EXPIRED');
      }
    });

    test('VOUCHER_NOT_FOUND (404) also carries its code', () async {
      final adapter = FakeHttpAdapter((_) => apiError('VOUCHER_NOT_FOUND', status: 404));

      try {
        await VoucherService(dio: fakeDio(adapter)).validate(code: 'NOPE', items: _items);
        fail('expected a DioException');
      } on DioException catch (e) {
        expect(backendErrorCode(e), 'VOUCHER_NOT_FOUND');
      }
    });
  });
}
