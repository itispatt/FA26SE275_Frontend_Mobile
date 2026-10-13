/// Request payload for [AuthService.login].
class LoginDTO {
  const LoginDTO({required this.email, required this.password});

  final String email;
  final String password;

  Map<String, dynamic> toJson() => {'email': email, 'password': password};
}
