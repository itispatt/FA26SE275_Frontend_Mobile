import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/features/cart/presentation/widgets/voucher_picker_sheet.dart';
import 'package:fa26se275_mobile/features/vouchers/domain/entities/voucher.dart';

const _percent = Voucher(
  id: 'v1',
  code: 'SALE10',
  name: 'Giảm 10%',
  discountType: DiscountType.percent,
  discountValue: 10,
  maxDiscountAmount: 50000,
  minOrderValue: 100000,
  remainingQuantity: 7,
  endDate: null,
);

const _fixed = Voucher(
  id: 'v2',
  code: 'GIAM30K',
  name: 'Giảm 30k',
  description: 'Cho đơn bánh',
  discountType: DiscountType.fixedAmount,
  discountValue: 30000,
  minOrderValue: 500000,
);

Future<VoucherPage> _page(List<Voucher> vouchers, {bool hasNext = false}) async =>
    VoucherPage(data: vouchers, hasNextPage: hasNext, totalCount: vouchers.length);

/// Mounts a button that opens the sheet, then opens it.
Future<void> _openSheet(
  WidgetTester tester, {
  required Future<VoucherPage> Function(int page) loadVouchers,
  String? appliedCode,
  double subtotal = 300000,
  Future<String?> Function(String code)? onApply,
  Future<void> Function()? onRemove,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showVoucherPickerSheet(
                context,
                loadVouchers: loadVouchers,
                appliedCode: appliedCode,
                subtotal: subtotal,
                onApply: onApply ?? (_) async => null,
                onRemove: onRemove ?? () async {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
}

void main() {
  testWidgets('lists the available vouchers with name, code and benefit', (tester) async {
    await _openSheet(tester, loadVouchers: (_) => _page([_percent, _fixed]));

    expect(find.text('Giảm 10%'), findsWidgets); // name, plus the benefit line "Giảm 10% (tối đa …)"
    expect(find.text('SALE10'), findsOneWidget);
    expect(find.text('Giảm 10% (tối đa 50.000đ)'), findsOneWidget);
    expect(find.text('Giảm 30k'), findsOneWidget);
    expect(find.text('GIAM30K'), findsOneWidget);
    expect(find.text('Giảm 30.000đ'), findsOneWidget);
    expect(find.text('Còn 7 lượt'), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(2));
  });

  testWidgets('shows an empty message when there are no vouchers', (tester) async {
    await _openSheet(tester, loadVouchers: (_) => _page([]));

    expect(find.text('Hiện chưa có mã giảm giá nào.'), findsOneWidget);
  });

  testWidgets('ticking a voucher applies its code and closes the sheet on success', (tester) async {
    final applied = <String>[];
    await _openSheet(
      tester,
      loadVouchers: (_) => _page([_percent]),
      onApply: (code) async {
        applied.add(code);
        return null;
      },
    );

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    expect(applied, ['SALE10']);
    expect(find.text('Mã giảm giá'), findsNothing, reason: 'sheet closed');
  });

  testWidgets('a rejected voucher keeps the sheet open and shows the message', (tester) async {
    await _openSheet(tester, loadVouchers: (_) => _page([_percent]), onApply: (_) async => 'Mã giảm giá đã hết hạn.');

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    expect(find.text('Mã giảm giá đã hết hạn.'), findsOneWidget);
    expect(find.text('Mã giảm giá'), findsOneWidget, reason: 'sheet still open');
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse, reason: 'nothing was applied');
  });

  testWidgets('the applied voucher is ticked, and ticking it again removes it', (tester) async {
    var removed = 0;
    await _openSheet(
      tester,
      loadVouchers: (_) => _page([_percent, _fixed]),
      appliedCode: 'sale10', // backend codes are case-insensitive
      onRemove: () async => removed++,
    );

    final boxes = tester.widgetList<Checkbox>(find.byType(Checkbox)).toList();
    expect(boxes[0].value, isTrue);
    expect(boxes[1].value, isFalse);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(removed, 1);
    expect(find.text('Mã giảm giá'), findsNothing);
  });

  testWidgets('a voucher whose minimum is not met is flagged but can still be tried', (tester) async {
    final applied = <String>[];
    await _openSheet(
      tester,
      loadVouchers: (_) => _page([_fixed]),
      subtotal: 300000, // below GIAM30K's 500000 minimum
      onApply: (code) async {
        applied.add(code);
        return 'Đơn hàng chưa đạt giá trị tối thiểu để dùng mã này.';
      },
    );

    expect(find.text('Đơn tối thiểu 500.000đ — chưa đủ điều kiện'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();

    expect(applied, ['GIAM30K'], reason: 'the backend, not the UI, has the final say');
    expect(find.text('Đơn hàng chưa đạt giá trị tối thiểu để dùng mã này.'), findsOneWidget);
  });

  testWidgets('a voucher whose minimum is met has no warning', (tester) async {
    await _openSheet(tester, loadVouchers: (_) => _page([_percent]), subtotal: 300000);

    expect(find.text('Đơn tối thiểu 100.000đ'), findsOneWidget);
    expect(find.textContaining('chưa đủ điều kiện'), findsNothing);
  });

  group('manual entry', () {
    testWidgets('applies the typed code', (tester) async {
      final applied = <String>[];
      await _openSheet(
        tester,
        loadVouchers: (_) => _page([]),
        onApply: (code) async {
          applied.add(code);
          return null;
        },
      );

      await tester.enterText(find.byType(TextField), '  welcome5 ');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      expect(applied, ['welcome5'], reason: 'trimmed; the backend upper-cases it');
      expect(find.text('Mã giảm giá'), findsNothing);
    });

    testWidgets('an empty field asks for a code and sends nothing', (tester) async {
      var calls = 0;
      await _openSheet(
        tester,
        loadVouchers: (_) => _page([]),
        onApply: (_) async {
          calls++;
          return null;
        },
      );

      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      expect(calls, 0);
      expect(find.text('Vui lòng nhập mã giảm giá.'), findsOneWidget);
    });

    testWidgets('a rejected typed code shows the backend message and keeps the sheet open', (tester) async {
      await _openSheet(tester, loadVouchers: (_) => _page([]), onApply: (_) async => 'Mã giảm giá không tồn tại.');

      await tester.enterText(find.byType(TextField), 'NOPE');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      expect(find.text('Mã giảm giá không tồn tại.'), findsOneWidget);
      expect(find.text('Mã giảm giá'), findsOneWidget);
    });
  });

  testWidgets('while a code is being validated the other controls are disabled', (tester) async {
    final gate = Completer<String?>();
    var calls = 0;
    await _openSheet(
      tester,
      loadVouchers: (_) => _page([_percent, _fixed]),
      onApply: (_) {
        calls++;
        return gate.future;
      },
    );

    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    expect(calls, 1);

    // A second tap on the other voucher while the first is pending is ignored.
    await tester.tap(find.text('Giảm 30k'), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);

    gate.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Mã giảm giá'), findsNothing);
  });

  group('loading the list', () {
    testWidgets('shows the error with a retry that reloads', (tester) async {
      var attempts = 0;
      await _openSheet(
        tester,
        loadVouchers: (_) async {
          attempts++;
          if (attempts == 1) throw Exception('offline');
          return _page([_percent]);
        },
      );

      expect(find.text('Không tải được danh sách mã giảm giá.'), findsOneWidget);
      expect(find.textContaining('offline'), findsNothing, reason: 'no raw exception text');

      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text('SALE10'), findsOneWidget);
    });

    testWidgets('"Xem thêm" fetches the next page and appends it', (tester) async {
      final requested = <int>[];
      await _openSheet(
        tester,
        loadVouchers: (page) {
          requested.add(page);
          return page == 0 ? _page([_percent], hasNext: true) : _page([_fixed]);
        },
      );

      expect(find.text('GIAM30K'), findsNothing);
      await tester.ensureVisible(find.text('Xem thêm'));
      await tester.tap(find.text('Xem thêm'));
      await tester.pumpAndSettle();

      expect(requested, [0, 1]);
      expect(find.text('SALE10'), findsOneWidget);
      expect(find.text('GIAM30K'), findsOneWidget);
      expect(find.text('Xem thêm'), findsNothing, reason: 'last page reached');
    });
  });
}
