import 'dart:async';

/// Fired when a session dies and can't be silently refreshed (refresh itself
/// 401s, or a retried request still 401s). [AuthSession] listens so
/// `core/network` doesn't need to import the auth feature (which would
/// create a circular dependency, since [AuthSession] owns `AuthService`).
/// Mirrors the web app's `AUTH_FORCED_LOGOUT_EVENT`.
class AuthEvents {
  AuthEvents._();
  static final AuthEvents instance = AuthEvents._();

  final _controller = StreamController<void>.broadcast();

  Stream<void> get forcedLogout => _controller.stream;

  void emitForcedLogout() => _controller.add(null);
}
