/// Request payload for [AuthService.resetPassword]. `code` is the same OTP
/// already confirmed by `/auth/forgot-password/verify` — the backend
/// re-checks it here rather than issuing a separate reset token.
class ResetPasswordDTO {
  const ResetPasswordDTO({required this.email, required this.code, required this.newPassword});

  final String email;
  final String code;
  final String newPassword;

  Map<String, dynamic> toJson() => {'email': email, 'code': code, 'newPassword': newPassword};
}
