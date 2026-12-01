import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/core/network/api_error.dart';
import 'package:fa26se275_mobile/core/network/api_error_messages.dart';

DioException _dioError(Object? body, {int status = 400}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    response: Response(requestOptions: options, statusCode: status, data: body),
    type: DioExceptionType.badResponse,
  );
}

void main() {
  group('backendErrorCode', () {
    test('reads the code from the ApiResponse body', () {
      expect(backendErrorCode(_dioError({'success': false, 'code': 'VOUCHER_EXPIRED', 'message': 'x'})), 'VOUCHER_EXPIRED');
    });

    test('is null when the body has no code (DTO validation errors)', () {
      expect(backendErrorCode(_dioError({'success': false, 'message': 'must not be blank'})), isNull);
    });

    test('is null for non-Dio errors, empty codes and non-map bodies', () {
      expect(backendErrorCode(Exception('boom')), isNull);
      expect(backendErrorCode(_dioError({'code': ''})), isNull);
      expect(backendErrorCode(_dioError('plain text')), isNull);
    });
  });

  group('apiErrorMessage', () {
    const voucherCodes = [
      'VOUCHER_NOT_FOUND',
      'VOUCHER_NOT_ACTIVE',
      'VOUCHER_NOT_STARTED',
      'VOUCHER_EXPIRED',
      'VOUCHER_OUT_OF_STOCK',
      'VOUCHER_MIN_ORDER_NOT_MET',
      'VOUCHER_USAGE_LIMIT_REACHED',
    ];

    test('each of the seven voucher codes has its own Vietnamese message', () {
      final messages = <String>{};
      for (final code in voucherCodes) {
        final message = apiErrorMessage(_dioError({'code': code, 'message': 'English backend text'}));
        expect(message, isNot('English backend text'), reason: code);
        expect(message, isNot(contains('Có lỗi xảy ra')), reason: code);
        messages.add(message);
      }
      expect(messages, hasLength(voucherCodes.length), reason: 'messages must be distinct per code');
    });

    test('maps by code, not by the backend message text', () {
      final a = apiErrorMessage(_dioError({'code': 'VOUCHER_EXPIRED', 'message': 'Voucher has expired'}));
      final b = apiErrorMessage(_dioError({'code': 'VOUCHER_EXPIRED', 'message': 'something reworded'}));
      expect(a, b);
    });

    test('covers the non-voucher order, shipping and payment codes', () {
      for (final code in [
        'SHIPPING_RATE_NOT_FOUND',
        'PRODUCT_NOT_AVAILABLE',
        'INSUFFICIENT_STOCK',
        'ORDER_CANNOT_CANCEL',
        'ORDER_NOT_DELIVERED',
        'PAYMENT_NOT_PENDING',
        'PAYOS_CREATE_LINK_FAILED',
      ]) {
        final message = apiErrorMessage(_dioError({'code': code, 'message': 'English'}));
        expect(message, isNot('English'), reason: code);
      }
    });

    test('falls back to the backend message when the code is unknown or absent', () {
      expect(apiErrorMessage(_dioError({'code': 'SOMETHING_NEW', 'message': 'Tên không hợp lệ'})), 'Tên không hợp lệ');
      expect(apiErrorMessage(_dioError({'message': 'Receiver name must not be blank'})), 'Receiver name must not be blank');
    });

    test('never returns a raw exception dump', () {
      final dump = apiErrorMessage(_dioError(null, status: 500));
      expect(dump, isNot(contains('DioException')));
      expect(apiErrorMessage(Exception('boom')), isNot(contains('boom')));
      expect(apiErrorMessage(Exception('boom'), fallback: 'Không thể đặt hàng.'), 'Không thể đặt hàng.');
    });
  });

  group('isVoucherError', () {
    test('is true only for voucher codes', () {
      expect(isVoucherError(_dioError({'code': 'VOUCHER_USAGE_LIMIT_REACHED'})), isTrue);
      expect(isVoucherError(_dioError({'code': 'INSUFFICIENT_STOCK'})), isFalse);
      expect(isVoucherError(_dioError({'message': 'no code'})), isFalse);
    });
  });
}
