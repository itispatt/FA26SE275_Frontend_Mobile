/// Request payload for [AuthService.resetPassword].
class ResetPasswordDTO {
  const ResetPasswordDTO({required this.email, required this.newPassword});

  final String email;
  final String newPassword;

  Map<String, dynamic> toJson() => {'email': email, 'newPassword': newPassword};
}
