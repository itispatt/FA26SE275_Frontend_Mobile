import 'package:fa26se275_mobile/core/utils/currency_utils.dart';
import 'package:fa26se275_mobile/features/products/domain/entities/product.dart';
import 'package:flutter_test/flutter_test.dart';

ProductUnit _unit(String name, double? grams) => ProductUnit(id: 'u', name: name, price: 1, weightGram: grams);

void main() {
  group('formatVnd', () {
    test('groups thousands with dots and adds the đ suffix', () {
      expect(formatVnd(0), '0đ');
      expect(formatVnd(500), '500đ');
      expect(formatVnd(50000), '50.000đ');
      expect(formatVnd(1180000), '1.180.000đ');
    });

    test('rounds to whole dong and handles negatives', () {
      expect(formatVnd(42500.4), '42.500đ');
      expect(formatVnd(-25000), '-25.000đ');
    });
  });

  group('ProductUnit.label', () {
    test('shows grams below 1kg', () {
      expect(_unit('Gói', 150).label, 'Gói (150g)');
    });

    test('shows whole kg', () {
      expect(_unit('kg', 1000).label, 'kg (1kg)');
    });

    test('shows fractional kg with a decimal comma', () {
      expect(_unit('Thùng', 3600).label, 'Thùng (3,6kg)');
      expect(_unit('Bao', 1250).label, 'Bao (1,25kg)');
    });

    test('falls back to the bare name without a weight', () {
      expect(_unit('Gói', null).label, 'Gói');
      expect(_unit('Gói', 0).label, 'Gói');
    });
  });
}
