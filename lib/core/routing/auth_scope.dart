import 'package:flutter/widgets.dart';
import 'auth_session.dart';

/// Exposes the app-wide [AuthSession] to any widget below it in the tree,
/// so screens (e.g. the login stub, per-role profile screens) can read the
/// current role or call [AuthSession.setRole]/[AuthSession.signOut] without
/// each screen needing the session threaded through its constructor.
class AuthScope extends InheritedNotifier<AuthSession> {
  const AuthScope({super.key, required AuthSession session, required super.child}) : super(notifier: session);

  static AuthSession of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AuthScope>();
    assert(scope != null, 'AuthScope.of() called with no AuthScope ancestor');
    return scope!.notifier!;
  }
}
