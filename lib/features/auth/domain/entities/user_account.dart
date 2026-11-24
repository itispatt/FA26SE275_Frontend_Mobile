import '../../../../core/constants/app_role.dart';

/// Authenticated account entity (name, email, role) — [AuthService.login]
/// builds this from the real `/users/me` response; no id field since no
/// screen currently needs the account's own user id.
class UserAccount {
  const UserAccount({required this.name, required this.email, required this.role});

  final String name;
  final String email;
  final AppRole role;
}
