/// Data-layer state for an in-progress OTP challenge (sign-up or password
/// reset). Pure in-memory mock state, not a wire format — no separate domain
/// entity needed since nothing outside the data layer needs it as an entity.
class OtpPendingModel {
  const OtpPendingModel({
    required this.email,
    required this.name,
    required this.expiresAt,
    required this.resendAvailableAt,
    required this.attemptsLeft,
  });

  final String email;
  final String name;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
  final int attemptsLeft;
}
