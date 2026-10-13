import 'package:flutter/foundation.dart';
import '../../features/auth/data/datasources/auth_service.dart';
import '../../features/auth/domain/entities/user_account.dart';
import '../constants/app_role.dart';

/// Session/auth-state holder for the router guard, plus the (mock) auth
/// service the auth screens talk to. Call [signIn] with a user to
/// authenticate; it is a [ChangeNotifier] so `GoRouter(refreshListenable:)`
/// re-evaluates its redirect on change.
class AuthSession extends ChangeNotifier {
  final service = AuthService();

  UserAccount? _user;
  AppRole get role => _user?.role ?? AppRole.guest;
  UserAccount? get user => _user;
  bool get isAuthenticated => role.isAuthenticated;

  void signIn(UserAccount user) {
    _user = user;
    notifyListeners();
  }

  void signOut() {
    if (_user == null) return;
    _user = null;
    notifyListeners();
  }
}
