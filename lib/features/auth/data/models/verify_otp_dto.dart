/// Request payload for OTP verification calls.
class VerifyOtpDTO {
  const VerifyOtpDTO({required this.email, required this.code});

  final String email;
  final String code;

  Map<String, dynamic> toJson() => {'email': email, 'code': code};
}
