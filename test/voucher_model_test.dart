import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/vouchers/data/models/voucher_model.dart';
import 'package:fa26se275_mobile/features/vouchers/domain/entities/voucher.dart';

void main() {
  group('VoucherModel.fromJson', () {
    test('parses a PERCENT voucher with every field', () {
      final v = VoucherModel.fromJson({
        'id': 'v-1',
        'code': 'SALE10',
        'name': 'Giảm 10%',
        'description': 'Cho đơn từ 200k',
        'discountType': 'PERCENT',
        'discountValue': 10,
        'maxDiscountAmount': 50000,
        'minOrderValue': 200000,
        'remainingQuantity': 7,
        'maxUsagePerCustomer': 2,
        'startDate': '2026-12-01T00:00:00',
        'endDate': '2026-12-31T23:59:59',
      });

      expect(v.id, 'v-1');
      expect(v.code, 'SALE10');
      expect(v.discountType, DiscountType.percent);
      expect(v.discountValue, 10);
      expect(v.maxDiscountAmount, 50000);
      expect(v.minOrderValue, 200000);
      expect(v.remainingQuantity, 7);
      expect(v.maxUsagePerCustomer, 2);
      expect(v.startDate, DateTime(2026, 12, 1));
      expect(v.endDate, DateTime(2026, 12, 31, 23, 59, 59));
    });

    test('parses a FIXED_AMOUNT voucher whose maxDiscountAmount is null', () {
      final v = VoucherModel.fromJson({
        'id': 'v-2',
        'code': 'GIAM30K',
        'name': 'Giảm 30k',
        'discountType': 'FIXED_AMOUNT',
        'discountValue': 30000,
        'maxDiscountAmount': null,
        'minOrderValue': 0,
      });

      expect(v.discountType, DiscountType.fixedAmount);
      expect(v.discountValue, 30000);
      expect(v.maxDiscountAmount, isNull);
    });

    test('accepts decimals as well as integers for money fields', () {
      final v = VoucherModel.fromJson({'discountType': 'PERCENT', 'discountValue': 12.5, 'minOrderValue': 99999.5});
      expect(v.discountValue, 12.5);
      expect(v.minOrderValue, 99999.5);
    });

    test('tolerates missing optional fields', () {
      final v = VoucherModel.fromJson({'id': 'v-3', 'code': 'X', 'name': 'X', 'discountType': 'PERCENT', 'discountValue': 5});

      expect(v.description, '');
      expect(v.minOrderValue, 0);
      expect(v.remainingQuantity, isNull);
      expect(v.maxUsagePerCustomer, isNull);
      expect(v.startDate, isNull);
      expect(v.endDate, isNull);
    });

    test('treats an unknown or missing discountType as a fixed amount', () {
      expect(VoucherModel.fromJson({'discountType': 'BUY_ONE_GET_ONE'}).discountType, DiscountType.fixedAmount);
      expect(VoucherModel.fromJson({}).discountType, DiscountType.fixedAmount);
    });

    test('an unparseable date becomes null instead of throwing', () {
      final v = VoucherModel.fromJson({'discountType': 'PERCENT', 'endDate': 'not-a-date'});
      expect(v.endDate, isNull);
    });
  });

  group('Voucher.meetsMinOrder', () {
    const v = Voucher(id: 'v', code: 'C', name: 'N', discountType: DiscountType.percent, discountValue: 10, minOrderValue: 200000);

    test('is true at and above the minimum, false below it', () {
      expect(v.meetsMinOrder(200000), isTrue);
      expect(v.meetsMinOrder(250000), isTrue);
      expect(v.meetsMinOrder(199999), isFalse);
    });

    test('is always true when the voucher has no minimum', () {
      const free = Voucher(id: 'v', code: 'C', name: 'N', discountType: DiscountType.fixedAmount, discountValue: 1);
      expect(free.meetsMinOrder(0), isTrue);
    });
  });

  group('VoucherModel.previewFromJson', () {
    test('parses the /vouchers/validate response', () {
      final p = VoucherModel.previewFromJson({
        'voucherId': 'v-1',
        'code': 'SALE10',
        'name': 'Giảm 10%',
        'discountType': 'PERCENT',
        'discountValue': 10,
        'orderValue': 300000,
        'discountAmount': 30000,
        'amountAfterVoucher': 270000,
      });

      expect(p.voucherId, 'v-1');
      expect(p.code, 'SALE10');
      expect(p.discountType, DiscountType.percent);
      expect(p.orderValue, 300000);
      expect(p.discountAmount, 30000);
      expect(p.amountAfterVoucher, 270000);
    });

    test('a voucher bigger than the goods total leaves 0 after the voucher', () {
      final p = VoucherModel.previewFromJson({
        'voucherId': 'v-9',
        'code': 'BIG',
        'name': 'Big',
        'discountType': 'FIXED_AMOUNT',
        'discountValue': 500000,
        'orderValue': 120000,
        'discountAmount': 120000,
        'amountAfterVoucher': 0,
      });

      expect(p.discountAmount, p.orderValue);
      expect(p.amountAfterVoucher, 0);
    });
  });
}
