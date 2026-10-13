import '../../../../core/constants/app_role.dart';

/// Authenticated account entity. Mirrors the mock backend's account shape
/// exactly (name, email, role) — there is no real id yet, so none is added.
class UserAccount {
  const UserAccount({required this.name, required this.email, required this.role});

  final String name;
  final String email;
  final AppRole role;
}
