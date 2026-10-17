import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'core/l10n/locale_controller.dart';
import 'core/routing/app_router.dart';
import 'core/routing/auth_scope.dart';
import 'core/routing/auth_session.dart';
import 'core/theme/app_theme.dart';
import 'features/cart/data/datasources/cart_controller.dart';
import 'features/cart/presentation/cart_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Loads `.env` (gitignored — see `.env.example`) so a real/staging backend
  // URL never has to be hardcoded in source. Optional: `ApiConstants.baseUrl`
  // falls back to a per-platform dev loopback default when `.env` has no
  // `API_BASE_URL` (or doesn't exist at all), so a fresh clone still runs.
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    dotenv.testLoad(mergeWith: const {});
  }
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
  final _locale = LocaleController();
  late final GoRouter _router = buildAppRouter(_session);

  @override
  void dispose() {
    _session.dispose();
    _cart.dispose();
    _locale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LocaleScope(
      controller: _locale,
      child: AuthScope(
        session: _session,
        child: CartScope(
          controller: _cart,
          // Rebuild on language change so Material widgets pick up the new locale.
          child: ListenableBuilder(
            listenable: _locale,
            builder: (context, _) => MaterialApp.router(
              title: 'BakeAI',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light,
              routerConfig: _router,
              locale: _locale.locale,
              supportedLocales: [for (final code in supportedLanguages) Locale(code)],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
