/// Mobile-side roles: Guest and Customer. Store, Staff, Admin, Manager and
/// BakerStaff are web-only. `guest` represents the unauthenticated state.
enum AppRole { guest, customer }

extension AppRoleX on AppRole {
  bool get isAuthenticated => this != AppRole.guest;
}
