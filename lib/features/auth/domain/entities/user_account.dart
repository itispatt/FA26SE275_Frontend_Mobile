import '../../../../core/constants/app_role.dart';

/// Authenticated account entity — [AuthService] builds this from the real
/// `/users/me` response. [id] is the backend user id, used to key per-account
/// local state such as the profile-completion "seen" flag.
class UserAccount {
  const UserAccount({required this.id, required this.name, required this.email, required this.role});

  final String id;
  final String name;
  final String email;
  final AppRole role;
}
