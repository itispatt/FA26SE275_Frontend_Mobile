import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'core/api/cart_service.dart';
import 'core/network/dio_client.dart';
import 'core/realtime/live_notification_snackbar.dart';
import 'core/routing/app_router.dart';
import 'core/routing/auth_scope.dart';
import 'core/routing/auth_session.dart';
import 'core/storage/token_storage.dart';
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
  await DioClient.init();
  await TokenStorage.purgeLegacyToken();
  // Restore the previous session from the persisted refresh cookie. Capped
  // so a slow/unreachable backend can't hold the splash screen for the full
  // 15s Dio timeout — on timeout the app just starts as guest.
  final session = AuthSession();
  try {
    await session.restore().timeout(const Duration(seconds: 6));
  } catch (_) {}
  runApp(AppRoot(session: session));
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key, this.session});

  /// Pre-restored session from `main()`; tests may omit it.
  final AuthSession? session;

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  late final AuthSession _session = widget.session ?? AuthSession();
  final _cart = CartController();
  late final GoRouter _router = buildAppRouter(_session);

  /// Root messenger, so live-notification snackbars can be shown from
  /// outside any screen's context.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final StreamSubscription<Object?> _liveNotifications;
  late final StreamSubscription<String> _cartErrors;
  late final StreamSubscription<void> _sessionEnded;

  @override
  void initState() {
    super.initState();
    _liveNotifications = listenForLiveNotifications(router: _router, messengerKey: _messengerKey);
    _cartErrors = _cart.errors.listen((message) {
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    });
    _sessionEnded = _session.sessionEnded.listen((_) {
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Phiên đăng nhập đã kết thúc. Vui lòng đăng nhập lại.')));
    });
    _session.addListener(_bindCart);
    _bindCart();
  }

  /// Keeps the cart pointed at the signed-in account.
  void _bindCart() {
    final user = _session.user;
    if (user == null || !_session.isAuthenticated) {
      _cart.signOut();
      return;
    }
    _cart.signIn(user.id, service: CartService());
  }

  @override
  void dispose() {
    _liveNotifications.cancel();
    _cartErrors.cancel();
    _sessionEnded.cancel();
    _session.removeListener(_bindCart);
    _session.dispose();
    _cart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthScope(
      session: _session,
      child: CartScope(
        controller: _cart,
        child: MaterialApp.router(
          title: 'BakeAI',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: _router,
          scaffoldMessengerKey: _messengerKey,
          // Vietnamese is the only display language (team decision); the
          // localization delegates stay so Material widgets such as the date
          // picker and dialogs render in Vietnamese too.
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
  }
}
