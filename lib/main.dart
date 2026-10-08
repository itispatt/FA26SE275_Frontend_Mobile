import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

<<<<<<< Updated upstream
=======
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/cart/cart_controller.dart';
import 'core/cart/cart_scope.dart';
import 'core/l10n/locale_controller.dart';
>>>>>>> Stashed changes
import 'core/routing/app_router.dart';
import 'core/routing/auth_scope.dart';
import 'core/routing/auth_session.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(const AppRoot());
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  final _session = AuthSession();
  final _cart = CartController();
  late final GoRouter _router = buildAppRouter(_session);

  @override
  void dispose() {
    _session.dispose();
<<<<<<< Updated upstream
=======
    _cart.dispose();
    widget.localeController.dispose();
>>>>>>> Stashed changes
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
<<<<<<< Updated upstream
    return AuthScope(
      session: _session,
      child: MaterialApp.router(
        title: 'FA26SE275',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: _router,
=======
    return LocaleScope(
      controller: widget.localeController,
      child: AuthScope(
        session: _session,
        child: CartScope(
          controller: _cart,
          // Rebuild on language change so Material widgets pick up the new locale.
          child: ListenableBuilder(
            listenable: widget.localeController,
            builder: (context, _) => MaterialApp.router(
              title: 'BakeAI',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              routerConfig: _router,
              locale: widget.localeController.locale,
              supportedLocales: [for (final code in supportedLanguages) Locale(code)],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
            ),
          ),
        ),
>>>>>>> Stashed changes
      ),
    );
  }
}
