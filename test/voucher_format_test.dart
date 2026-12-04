import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/vouchers/domain/entities/voucher.dart';
import 'package:fa26se275_mobile/features/vouchers/presentation/voucher_format.dart';

Voucher _voucher({
  DiscountType type = DiscountType.percent,
  double value = 10,
  double? cap,
  double minOrder = 0,
  int? remaining,
  DateTime? end,
}) => Voucher(
  id: 'v',
  code: 'C',
  name: 'N',
  discountType: type,
  discountValue: value,
  maxDiscountAmount: cap,
  minOrderValue: minOrder,
  remainingQuantity: remaining,
  endDate: end,
);

void main() {
  test('formatDong uses the app-wide formatVnd format (dot-grouped, đ suffix)', () {
    expect(formatDong(30000), '30.000đ');
    expect(formatDong(0), '0đ');
    expect(formatDong(1234.6), '1.235đ');
  });

  group('voucherBenefitText', () {
    test('percentage with a cap', () {
      expect(voucherBenefitText(_voucher(value: 10, cap: 50000)), 'Giảm 10% (tối đa 50.000đ)');
    });

    test('percentage without a cap', () {
      expect(voucherBenefitText(_voucher(value: 15)), 'Giảm 15%');
    });

    test('a fractional percentage keeps its decimals', () {
      expect(voucherBenefitText(_voucher(value: 12.5)), 'Giảm 12.5%');
    });

    test('fixed amount', () {
      expect(voucherBenefitText(_voucher(type: DiscountType.fixedAmount, value: 30000)), 'Giảm 30.000đ');
    });

    test('fixed amount ignores a stray cap', () {
      expect(voucherBenefitText(_voucher(type: DiscountType.fixedAmount, value: 30000, cap: 99)), 'Giảm 30.000đ');
    });
  });

  group('voucherMinOrderText', () {
    test('shows the minimum when there is one', () {
      expect(voucherMinOrderText(_voucher(minOrder: 200000)), 'Đơn tối thiểu 200.000đ');
    });

    test('is null with no minimum', () {
      expect(voucherMinOrderText(_voucher()), isNull);
    });
  });

  group('voucherExpiryText', () {
    test('formats dd/MM/yyyy with zero padding', () {
      expect(voucherExpiryText(_voucher(end: DateTime(2026, 12, 5))), 'HSD: 05/12/2026');
      expect(voucherExpiryText(_voucher(end: DateTime(2027, 1, 31, 23, 59))), 'HSD: 31/01/2027');
    });

    test('is null without an end date', () {
      expect(voucherExpiryText(_voucher()), isNull);
    });
  });

  group('voucherRemainingText', () {
    test('shows the remaining uses', () {
      expect(voucherRemainingText(_voucher(remaining: 7)), 'Còn 7 lượt');
    });

    test('is null when unknown', () {
      expect(voucherRemainingText(_voucher()), isNull);
    });
  });
}
