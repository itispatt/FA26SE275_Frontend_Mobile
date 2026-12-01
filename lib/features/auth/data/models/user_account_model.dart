import '../../../../core/constants/app_role.dart';
import '../../domain/entities/user_account.dart';

AppRole _roleFromJson(String? value) {
  return AppRole.values.firstWhere((r) => r.name == value, orElse: () => AppRole.customer);
}

/// Data-layer model mirroring `MockUser`: owns `fromJson`/`toJson` and maps to
/// the domain [UserAccount] entity via [toEntity].
class UserAccountModel {
  const UserAccountModel({required this.id, required this.name, required this.email, required this.role});

  final String id;
  final String name;
  final String email;
  final AppRole role;

  factory UserAccountModel.fromJson(Map<String, dynamic> json) {
    return UserAccountModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String,
      email: json['email'] as String,
      role: _roleFromJson(json['role'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'email': email, 'role': role.name};

  UserAccount toEntity() => UserAccount(id: id, name: name, email: email, role: role);
}
