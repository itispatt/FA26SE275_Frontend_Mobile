/// Mobile-side roles. Mirrors the web app's `UserRole` in
/// `src/types/user.ts` ("admin" | "staff" | "store" | "baker") *except* the
/// web has no separate "learner" role — see the inconsistency notes handed
/// back with this scaffold. `guest` represents the unauthenticated state,
/// analogous to the web's `PublicRoute`/`ProtectedRoute` split.
enum AppRole { guest, learner, baker, store }

extension AppRoleX on AppRole {
  bool get isAuthenticated => this != AppRole.guest;
}
