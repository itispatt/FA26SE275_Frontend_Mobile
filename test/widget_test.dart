import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fa26se275_mobile/main.dart';

void main() {
  // The login screen's "remember me" flow calls SharedPreferences.getInstance(),
  // which hangs forever on the real platform channel when no mock is
  // registered — this gives it an in-memory implementation instead.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('App boots to the guest home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const AppRoot());
    await tester.pumpAndSettle();

    expect(find.text('Welcome'), findsWidgets);
  });

  testWidgets('Guest can sign in as Customer, use the bottom nav, and sign out', (WidgetTester tester) async {
    await tester.pumpWidget(const AppRoot());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Chào mừng trở lại'), findsOneWidget);

    // Tap the mock-accounts dev picker to autofill the demo Customer login.
    await tester.tap(find.text('Customer: customer@example.com'));
    await tester.pump();
    // The submit button sits below the fold in the auth screen's scroll
    // view at test-window size — scroll it into view before tapping.
    await tester.ensureVisible(find.text('Đăng nhập').last);
    await tester.tap(find.text('Đăng nhập').last);
    // Mock login + home-screen data fetch both use artificial delays; the
    // home screen's loading spinner is indeterminate, which defeats
    // pumpAndSettle (it never stops scheduling frames), so advance the fake
    // clock by a fixed amount instead of waiting for things to "settle".
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 1200));

    expect(find.text('Home'), findsWidgets);

    await tester.tap(find.text('Công thức'));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('Recipes'), findsWidgets);

    await tester.tap(find.text('Hồ sơ'));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.scrollUntilVisible(find.text('Đăng xuất'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(find.text('Đăng xuất'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Welcome'), findsWidgets);
  });
}
