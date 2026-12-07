import 'dart:async';

import 'package:flutter/foundation.dart';
import '../api/auth_service.dart';
import '../api/profile_service.dart';
import '../api/recipe_service.dart';
import '../../features/auth/domain/entities/user_account.dart';
import '../../features/onboarding/data/onboarding_store.dart';
import '../constants/app_role.dart';
import '../network/auth_events.dart';
import '../realtime/notification_center.dart';

/// Session/auth-state holder for the router guard, plus the auth service the
/// auth screens talk to. Call [signIn] with a user to authenticate; it is a
/// [ChangeNotifier] so `GoRouter(refreshListenable:)` re-evaluates its
/// redirect on change. Also signs out automatically when [AuthEvents]
/// reports a dead session (expired refresh token), mirroring the web app's
/// `AuthContext` listening for `AUTH_FORCED_LOGOUT_EVENT`.
class AuthSession extends ChangeNotifier {
  AuthSession() {
    _forcedLogoutSubscription = AuthEvents.instance.forcedLogout.listen((_) {
      // Nobody was signed in (e.g. restore at launch): nothing to announce.
      if (_user == null) return;
      signOut();
      _sessionEnded.add(null);
    });
  }

  final _sessionEnded = StreamController<void>.broadcast();

  /// Fires when a signed-in customer is signed out by the app rather than by
  /// their own choice, so the UI can say why they are back on guest.
  Stream<void> get sessionEnded => _sessionEnded.stream;

  final service = AuthService();
  final _onboarding = OnboardingStore();
  late final StreamSubscription<void> _forcedLogoutSubscription;

  UserAccount? _user;
  bool _needsProfileCompletion = false;

  AppRole get role => _user?.role ?? AppRole.guest;
  UserAccount? get user => _user;
  bool get isAuthenticated => role.isAuthenticated;

  /// True while the signed-in customer must go through the profile-completion
  /// screen; the router sends every `/customer/*` route there until
  /// [completeProfile] is called.
  bool get needsProfileCompletion => _needsProfileCompletion;

  /// Signs the user back in from the persisted refresh cookie, if any.
  /// Call once before `runApp` so the router starts on the right screen.
  Future<void> restore() async {
    final user = await service.restoreSession();
    if (user != null) await signIn(user);
  }

  Future<void> signIn(UserAccount user) async {
    // Clears RecipeService's per-account caches (_myUserId, bookmarks, etc.)
    // even when signIn is reached without an explicit signOut in between
    // (e.g. switching accounts, forced re-login) — otherwise a stale
    // _myUserId from the previous account lingers and misattributes that
    // account's comments/bookmarks to the new one.
    RecipeService().resetSession();
    _user = user;
    // Restart so a switched account never keeps the previous one's socket
    // or count.
    NotificationCenter.instance
      ..stop()
      ..start(userId: user.id);
    _needsProfileCompletion = await _checkProfileCompletion(user);
    notifyListeners();
  }

  /// Called by the profile-completion screen after saving or "Để sau".
  void completeProfile() {
    if (!_needsProfileCompletion) return;
    _needsProfileCompletion = false;
    notifyListeners();
  }

  void signOut() {
    if (_user == null) return;
    _user = null;
    _needsProfileCompletion = false;
    RecipeService().resetSession();
    NotificationCenter.instance.stop();
    notifyListeners();
  }

  /// A failed check (e.g. offline) must not lock the user out of the app, so
  /// it falls back to "no completion needed"; the next sign-in checks again.
  Future<bool> _checkProfileCompletion(UserAccount user) async {
    try {
      final profile = await ProfileService().get();
      return await _onboarding.needsCompletion(user.id, profile);
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _forcedLogoutSubscription.cancel();
    _sessionEnded.close();
    super.dispose();
  }
}
