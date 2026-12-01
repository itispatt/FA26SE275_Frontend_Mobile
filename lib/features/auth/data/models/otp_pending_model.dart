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
    this.resumed = false,
  });

  final String email;
  final String name;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
  final int attemptsLeft;

  /// True when the code was sent in an earlier session rather than just now,
  /// so the OTP screen shouldn't claim "we've just sent a code".
  final bool resumed;

  OtpPendingModel withResendAvailableAt(DateTime value) => OtpPendingModel(
    email: email,
    name: name,
    expiresAt: expiresAt,
    resendAvailableAt: value,
    attemptsLeft: attemptsLeft,
    resumed: resumed,
  );
}
