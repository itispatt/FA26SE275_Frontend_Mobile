import 'package:flutter_test/flutter_test.dart';

import 'package:fa26se275_mobile/main.dart';

void main() {
  testWidgets('App boots to the guest home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const AppRoot());
    await tester.pumpAndSettle();

    expect(find.text('Welcome'), findsWidgets);
  });

  testWidgets('Guest can sign in as Learner and use the bottom nav', (WidgetTester tester) async {
    await tester.pumpWidget(const AppRoot());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn vai trò để tiếp tục'), findsOneWidget);

    await tester.tap(find.text('Vào với vai trò Learner'));
    await tester.pumpAndSettle();
    expect(find.text('Trang chủ'), findsWidgets);

    await tester.tap(find.text('Khám phá'));
    await tester.pumpAndSettle();
    expect(find.text('Khám phá'), findsWidgets);

    await tester.tap(find.text('Hồ sơ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng xuất'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome'), findsWidgets);
  });
}
