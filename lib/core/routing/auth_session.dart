import 'package:flutter/foundation.dart';
<<<<<<< Updated upstream
import '../constants/app_role.dart';

/// Minimal session/auth-state holder for the router guard.
///
/// This is scaffolding only — it has no real login flow wired to it. A
/// future auth feature should replace [role] assignment with the actual
/// authenticated user's role and call [notifyListeners] on change (already
/// exposed via [ChangeNotifier] so `GoRouter(refreshListenable: ...)` picks
/// up changes automatically).
=======
import '../auth/mock_auth_service.dart';
import '../constants/app_role.dart';

/// Session/auth-state holder for the router guard, plus the (mock) auth
/// service the auth screens talk to. Call [signIn] with a user to
/// authenticate; it is a [ChangeNotifier] so `GoRouter(refreshListenable:)`
/// re-evaluates its redirect on change.
>>>>>>> Stashed changes
class AuthSession extends ChangeNotifier {
  AppRole _role = AppRole.guest;

<<<<<<< Updated upstream
  AppRole get role => _role;
  bool get isAuthenticated => _role.isAuthenticated;

  void setRole(AppRole role) {
    if (_role == role) return;
    _role = role;
    notifyListeners();
  }

  void signOut() => setRole(AppRole.guest);
=======
  MockUser? _user;

  AppRole get role => _user?.role ?? AppRole.guest;
  MockUser? get user => _user;
  bool get isAuthenticated => role.isAuthenticated;

  void signIn(MockUser user) {
    _user = user;
    notifyListeners();
  }

  void signOut() {
    if (_user == null) return;
    _user = null;
    notifyListeners();
  }
>>>>>>> Stashed changes
}
