import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/payments/presentation/pages/payos_checkout_screen.dart';

void main() {
  const returnUrls = ['https://shop.example.com/payment/return', 'https://shop.example.com/payment/cancel'];

  group('isPayosReturnUrl', () {
    test('matches the configured return URL, with or without a query string', () {
      expect(isPayosReturnUrl('https://shop.example.com/payment/return', returnUrls), isTrue);
      expect(isPayosReturnUrl('https://shop.example.com/payment/return?code=00&id=abc', returnUrls), isTrue);
    });

    test('matches the configured cancel URL', () {
      expect(isPayosReturnUrl('https://shop.example.com/payment/cancel?cancel=true', returnUrls), isTrue);
    });

    test('does not match PayOS or bank pages', () {
      expect(isPayosReturnUrl('https://pay.payos.vn/web/abc', returnUrls), isFalse);
      expect(isPayosReturnUrl('https://shop.example.com/other', returnUrls), isFalse);
    });

    test('with nothing configured nothing ever matches', () {
      expect(isPayosReturnUrl('https://shop.example.com/payment/return', const []), isFalse);
    });

    test('blank entries are ignored and never match everything', () {
      expect(isPayosReturnUrl('https://anything.example.com', const ['', '   ']), isFalse);
    });

    test('surrounding whitespace in a configured URL is tolerated', () {
      expect(isPayosReturnUrl('https://shop.example.com/payment/return?x=1', const [' https://shop.example.com/payment/return ']), isTrue);
    });
  });
}
