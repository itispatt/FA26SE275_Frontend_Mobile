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

    test('never shows a backend message it does not know', () {
      for (final body in [
        {'code': 'SOMETHING_NEW', 'message': 'Something new happened'},
        {'code': 'CONFLICT', 'message': 'Something new happened'},
        {'message': 'Receiver name must not be blank'},
      ]) {
        expect(apiErrorMessage(_dioError(body), fallback: 'Không thể lưu.'), 'Không thể lưu.');
        expect(displayErrorMessage(_dioError(body), fallback: 'Không thể lưu.'), 'Không thể lưu.');
        expect(apiFailureMessage('Không thể lưu', _dioError(body)), 'Không thể lưu, vui lòng thử lại.');
      }
    });

    test('maps the order codes, naming the product from `data` when there is one', () {
      expect(apiErrorMessage(_dioError({'code': 'ORDER_RESERVATION_NOT_ACTIVE'})), contains('giữ hàng'));
      expect(apiErrorMessage(_dioError({'code': 'PRODUCT_DISCONTINUED'})), 'Có sản phẩm trong đơn đã ngừng bán.');
      expect(
        apiErrorMessage(_dioError({'code': 'PRODUCT_DISCONTINUED', 'data': {'productName': 'Bột mì'}})),
        '"Bột mì" đã ngừng bán.',
      );
      expect(
        apiErrorMessage(_dioError({
          'code': 'INSUFFICIENT_STOCK',
          'data': {'productName': 'Bột mì', 'available': 4, 'quantityUnit': 'BASE', 'unitName': 'gói'},
        })),
        '"Bột mì" chỉ còn 4 gói.',
      );
      expect(
        apiErrorMessage(_dioError({
          'code': 'INSUFFICIENT_STOCK',
          'data': {'productName': 'Bột mì', 'available': 0, 'quantityUnit': 'BASE'},
        })),
        '"Bột mì" đã hết hàng.',
      );
    });

    test('a shared code or an error without a code is never matched on the backend text', () {
      expect(
        apiErrorMessage(_dioError({'code': 'CONFLICT', 'message': 'Order reservation is no longer active'}), fallback: 'X'),
        'X',
      );
    });

    test('a code of its own wins over the backend message', () {
      expect(
        apiErrorMessage(_dioError({'code': 'ADDRESS_LIMIT_REACHED', 'message': 'Access denied'})),
        contains('5 địa chỉ'),
      );
    });

    test('translates FORBIDDEN, and falls back for an error without a code', () {
      expect(
        apiErrorMessage(_dioError({'code': 'FORBIDDEN', 'message': 'Access denied'}, status: 403)),
        'Bạn không có quyền thực hiện thao tác này.',
      );
      expect(apiErrorMessage(_dioError({'message': 'Access denied'}, status: 403), fallback: 'X'), 'X');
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
