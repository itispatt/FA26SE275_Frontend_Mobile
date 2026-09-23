import 'package:flutter/foundation.dart';
import '../constants/app_role.dart';

/// Minimal session/auth-state holder for the router guard.
///
/// This is scaffolding only — it has no real login flow wired to it. A
/// future auth feature should replace [role] assignment with the actual
/// authenticated user's role and call [notifyListeners] on change (already
/// exposed via [ChangeNotifier] so `GoRouter(refreshListenable: ...)` picks
/// up changes automatically).
class AuthSession extends ChangeNotifier {
  AppRole _role = AppRole.guest;

  AppRole get role => _role;
  bool get isAuthenticated => _role.isAuthenticated;

  void setRole(AppRole role) {
    if (_role == role) return;
    _role = role;
    notifyListeners();
  }

  void signOut() => setRole(AppRole.guest);
}
