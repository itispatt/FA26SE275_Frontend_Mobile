/// Request payload for [AuthService.register]. Phone/address/dateOfBirth/
/// gender aren't collected at sign-up, so they're sent empty — mirrors the
/// web app's `authService.register` (`src/services/authService.ts`).
class RegisterDTO {
  const RegisterDTO({required this.name, required this.email, required this.password});

  final String name;
  final String email;
  final String password;

  Map<String, dynamic> toJson() => {
    'fullName': name,
    'email': email,
    'password': password,
    'phone': '',
    'address': '',
    'dateOfBirth': '',
    'gender': '',
  };
}
