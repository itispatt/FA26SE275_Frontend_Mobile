import '../../../../core/constants/app_role.dart';
import '../../domain/entities/user_account.dart';

AppRole _roleFromJson(String? value) {
  return AppRole.values.firstWhere((r) => r.name == value, orElse: () => AppRole.customer);
}

/// Data-layer model mirroring `MockUser`: owns `fromJson`/`toJson` and maps to
/// the domain [UserAccount] entity via [toEntity].
class UserAccountModel {
  const UserAccountModel({required this.name, required this.email, required this.role});

  final String name;
  final String email;
  final AppRole role;

  factory UserAccountModel.fromJson(Map<String, dynamic> json) {
    return UserAccountModel(
      name: json['name'] as String,
      email: json['email'] as String,
      role: _roleFromJson(json['role'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'email': email, 'role': role.name};

  UserAccount toEntity() => UserAccount(name: name, email: email, role: role);
}
