import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:fa26se275_mobile/features/customer/customer_shell.dart';
import 'package:fa26se275_mobile/shared/widgets/back_to.dart';

GoRoute _page(String path) => GoRoute(path: path, builder: (_, _) => Text(path));

void main() {
  GoRouter router() => GoRouter(
        initialLocation: '/home',
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => CustomerShell(navigationShell: shell),
            branches: [
              for (final path in ['/home', '/recipes', '/scan', '/shop', '/profile'])
                StatefulShellBranch(routes: [_page(path)]),
            ],
          ),
          _page('/detail'),
          _page('/login'),
          GoRoute(path: '/register', builder: (_, _) => const BackTo(path: '/login', child: Text('/register'))),
        ],
      );

  testWidgets('Back on another tab returns Home', (tester) async {
    final r = router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: r));
    r.go('/shop');
    await tester.pumpAndSettle();

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(r.state.uri.path, '/home');
  });

  testWidgets('leaving from Home takes two presses', (tester) async {
    var exits = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') exits++;
      return null;
    });
    await tester.pumpWidget(MaterialApp.router(routerConfig: router()));

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Nhấn lần nữa để thoát'), findsOneWidget);
    expect(exits, 0);

    // The window expires: the next press only warns again.
    await tester.pump(const Duration(seconds: 3));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exits, 0);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exits, 1);
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('go Home then push in the same frame keeps Home underneath', (tester) async {
    final r = router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: r));
    r.go('/shop');
    await tester.pumpAndSettle();

    r.go('/home');
    r.push('/detail');
    await tester.pumpAndSettle();
    expect(find.text('/detail'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('/home'), findsOneWidget);
  });

  testWidgets('BackTo redirects system Back', (tester) async {
    final r = router();
    await tester.pumpWidget(MaterialApp.router(routerConfig: r));
    r.go('/register');
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('/login'), findsOneWidget);
  });
}
