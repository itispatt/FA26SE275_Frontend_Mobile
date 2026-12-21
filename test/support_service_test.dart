import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fa26se275_mobile/core/api/support_service.dart';
import 'package:fa26se275_mobile/features/orders/data/models/order_model.dart';
import 'package:fa26se275_mobile/features/orders/domain/entities/order.dart';
import 'package:fa26se275_mobile/features/support/data/models/support_request_model.dart';
import 'package:fa26se275_mobile/features/support/domain/entities/support_request.dart';
import 'package:fa26se275_mobile/features/support/presentation/support_texts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dio.dart';

Order _order(String status, {String type = 'NORMAL'}) => OrderModel.fromJson({
  'id': 'o-1',
  'createdAt': '2026-12-10T09:00:00',
  'status': status,
  'paymentMethod': 'COD',
  'type': type,
  'productsPrice': 100000,
  'total': 100000,
  'items': [
    {'id': 'line-1', 'quantity': 2, 'unitPrice': 100000, 'lineTotal': 200000},
  ],
}).toEntity();

SupportRequest _request(String reason, String status) => supportRequestFromJson({
  'id': 's',
  'type': 'COMPLAINT',
  'reason': reason,
  'status': status,
  'createdAt': '2026-12-12T09:00:00',
});

void main() {
  group('canReportLateDelivery', () {
    test('is offered while delivering, or 48h after ordering if not shipped yet', () {
      final justBefore = DateTime(2026, 12, 12, 8, 59);
      final after = DateTime(2026, 12, 12, 9);
      bool can(String status, DateTime now) => canReportLateDelivery(_order(status), const [], now: now);

      expect(can('SHIPPING', justBefore), isTrue);
      for (final status in ['PENDING', 'CONFIRMED', 'READY_TO_SHIP']) {
        expect(can(status, justBefore), isFalse, reason: status);
        expect(can(status, after), isTrue, reason: status);
      }
      for (final status in ['AWAITING_PAYMENT', 'DELIVERED', 'RETURNED', 'CANCELLED']) {
        expect(can(status, after), isFalse, reason: status);
      }
    });

    test('is blocked only while an earlier one is open', () {
      bool can(String status) => canReportLateDelivery(_order('SHIPPING'), [_request('LATE_DELIVERY', status)]);

      expect(can('PENDING'), isFalse);
      expect(can('IN_PROGRESS'), isFalse);
      expect(can('COMPLETED'), isTrue);
      expect(can('REJECTED'), isTrue);
    });
  });

  group('canReportMissingItem', () {
    test('needs a delivered order that is not itself a replacement', () {
      expect(canReportMissingItem(_order('DELIVERED'), const []), isTrue);
      expect(canReportMissingItem(_order('SHIPPING'), const []), isFalse);
      expect(canReportMissingItem(_order('DELIVERED', type: 'REPLACEMENT'), const []), isFalse);
    });

    test('can be sent again only after a rejection', () {
      bool can(String status) => canReportMissingItem(_order('DELIVERED'), [_request('MISSING_ITEM', status)]);

      expect(can('REJECTED'), isTrue);
      expect(can('COMPLETED'), isFalse);
      expect(can('PENDING'), isFalse);
      // Another kind of complaint doesn't count.
      expect(canReportMissingItem(_order('DELIVERED'), [_request('LATE_DELIVERY', 'COMPLETED')]), isTrue);
    });
  });

  test('a cancelled replacement order is recognised by the cause it leaves behind', () {
    bool cancelled(String status, {String? cause, String? orderId}) => supportRequestFromJson({
      'reason': 'MISSING_ITEM',
      'status': status,
      'cause': cause,
      'replacementOrderId': orderId,
    }).isReplacementCancelled;

    expect(cancelled('IN_PROGRESS', cause: 'LOST'), isTrue);
    expect(cancelled('IN_PROGRESS'), isFalse);
    expect(cancelled('COMPLETED', cause: 'LOST', orderId: 'o-2'), isFalse);
    expect(cancelled('REJECTED', cause: 'LOST'), isFalse);
  });

  group('SupportService', () {
    test('sends the refund details as the BE expects them', () async {
      final adapter = FakeHttpAdapter((_) => apiOk(null));
      await SupportService(
        dio: fakeDio(adapter),
      ).createRefund('o-1', bankName: 'ACB', accountNumber: '0123456', accountHolder: 'AN');

      expect(adapter.last.path, '/api/v1/orders/o-1/refund-requests');
      expect(adapter.last.data, {'bankName': 'ACB', 'accountNumber': '0123456', 'accountHolder': 'AN'});
    });

    test('a missing-item complaint refers to order lines', () async {
      final adapter = FakeHttpAdapter((_) => apiOk(null));
      await SupportService(dio: fakeDio(adapter)).reportMissingItems(
        'o-1',
        description: 'Thiếu',
        items: const [MissingItem(orderItemId: 'line-1', quantity: 2)],
        evidenceUrls: ['https://x/a.jpg'],
      );

      expect(adapter.last.path, '/api/v1/orders/o-1/complaints');
      expect(adapter.last.data, {
        'reason': 'MISSING_ITEM',
        'description': 'Thiếu',
        'items': [
          {'orderItemId': 'line-1', 'quantity': 2},
        ],
        'evidenceUrls': ['https://x/a.jpg'],
      });
    });

    test('uploads a photo with an image content type and returns its URL', () async {
      final adapter = FakeHttpAdapter((_) => apiOk('https://x/a.png'));

      final url = await SupportService(dio: fakeDio(adapter)).uploadEvidence('assets/images/logo.png');

      expect(url, 'https://x/a.png');
      final part = (adapter.last.data as FormData).files.single;
      expect(part.key, 'file');
      expect(part.value.contentType.toString(), 'image/png');
    });

    test('refuses an unsupported or oversized photo without calling the BE', () async {
      final dir = await Directory.systemTemp.createTemp('evidence');
      addTearDown(() => dir.delete(recursive: true));
      final big = await File('${dir.path}/b.png').writeAsBytes(List.filled(SupportService.maxImageBytes + 1, 0));
      final adapter = FakeHttpAdapter((_) => apiOk(''));
      final service = SupportService(dio: fakeDio(adapter));

      await expectLater(service.uploadEvidence('${dir.path}/a.heic'), throwsException);
      await expectLater(service.uploadEvidence(big.path), throwsException);
      expect(adapter.requests, isEmpty);
    });
  });

  test('an account number shows only its last 4 digits', () {
    expect(maskAccountNumber('0123456789'), '•••6789');
    expect(maskAccountNumber('123'), '123');
  });
}
