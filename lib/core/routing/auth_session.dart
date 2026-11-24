import 'dart:async';

import 'package:flutter/foundation.dart';
import '../api/auth_service.dart';
import '../api/recipe_service.dart';
import '../../features/auth/domain/entities/user_account.dart';
import '../constants/app_role.dart';
import '../network/auth_events.dart';

/// Session/auth-state holder for the router guard, plus the auth service the
/// auth screens talk to. Call [signIn] with a user to authenticate; it is a
/// [ChangeNotifier] so `GoRouter(refreshListenable:)` re-evaluates its
/// redirect on change. Also signs out automatically when [AuthEvents]
/// reports a dead session (expired refresh token), mirroring the web app's
/// `AuthContext` listening for `AUTH_FORCED_LOGOUT_EVENT`.
class AuthSession extends ChangeNotifier {
  AuthSession() {
    _forcedLogoutSubscription = AuthEvents.instance.forcedLogout.listen((_) => signOut());
  }

  final service = AuthService();
  late final StreamSubscription<void> _forcedLogoutSubscription;

  UserAccount? _user;
  AppRole get role => _user?.role ?? AppRole.guest;
  UserAccount? get user => _user;
  bool get isAuthenticated => role.isAuthenticated;

  void signIn(UserAccount user) {
    // Clears RecipeService's per-account caches (_myUserId, bookmarks, etc.)
    // even when signIn is reached without an explicit signOut in between
    // (e.g. switching accounts, forced re-login) — otherwise a stale
    // _myUserId from the previous account lingers and misattributes that
    // account's comments/bookmarks to the new one.
    RecipeService().resetSession();
    _user = user;
    notifyListeners();
  }

  void signOut() {
    if (_user == null) return;
    _user = null;
    RecipeService().resetSession();
    notifyListeners();
  }

  @override
  void dispose() {
    _forcedLogoutSubscription.cancel();
    super.dispose();
  }
}
