import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fa26se275_mobile/shared/widgets/state_message.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('empty state shows icon and message, no button without an action', (tester) async {
    await tester.pumpWidget(_host(const StateMessage(icon: Icons.bookmark_border, message: 'Chưa có công thức đã lưu')));

    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    expect(find.text('Chưa có công thức đã lưu'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
  });

  testWidgets('error state shows the message and a "Thử lại" button that retries', (tester) async {
    var retries = 0;
    await tester.pumpWidget(_host(StateMessage.error(message: 'Không thể tải.', onRetry: () => retries++)));

    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Không thể tải.'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    expect(retries, 1);
  });

  testWidgets('custom action is shown and called', (tester) async {
    var cleared = false;
    await tester.pumpWidget(
      _host(
        StateMessage(
          icon: Icons.search_off,
          message: 'Không tìm thấy sản phẩm phù hợp.',
          actionLabel: 'Xóa bộ lọc',
          onAction: () => cleared = true,
        ),
      ),
    );

    await tester.tap(find.text('Xóa bộ lọc'));
    expect(cleared, isTrue);
  });
}
