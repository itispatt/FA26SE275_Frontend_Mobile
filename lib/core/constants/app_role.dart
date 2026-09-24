/// Mobile-side roles: Guest/Learner and Baker. Store, Staff and Admin are
/// web-only. `guest` represents the unauthenticated state.
enum AppRole { guest, learner, baker }

extension AppRoleX on AppRole {
  bool get isAuthenticated => this != AppRole.guest;
}
