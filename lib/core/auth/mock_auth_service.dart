import '../constants/app_role.dart';

/// Thrown with an i18n key (see `app_strings.dart`) as [key].
class AuthException implements Exception {
  const AuthException(this.key);
  final String key;
}

class MockUser {
  const MockUser({required this.name, required this.email, required this.role});
  final String name;
  final String email;
  final AppRole role;
}

/// State of an email-OTP request waiting to be confirmed.
class OtpPending {
  const OtpPending({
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

const _otpTtl = Duration(minutes: 5);
const _resendCooldown = Duration(seconds: 60);
const _maxAttempts = 5;
const _mockDelay = Duration(milliseconds: 400);

/// Mock OTP challenge shared by sign-up and password reset, mirroring the
/// web app's `createOtpChallenge` in `src/services/authService.ts`.
class _OtpChallenge {
  String? _name;
  String? _email;
  late DateTime _expiresAt;
  late DateTime _resendAt;
  int _attempts = 0;

  OtpPending? get pending {
    final email = _email;
    if (email == null) return null;
    return OtpPending(
      email: email,
      name: _name ?? '',
      expiresAt: _expiresAt,
      resendAvailableAt: _resendAt,
      attemptsLeft: (_maxAttempts - _attempts).clamp(0, _maxAttempts),
    );
  }

  OtpPending issue({required String name, required String email}) {
    final now = DateTime.now();
    _name = name;
    _email = email;
    _expiresAt = now.add(_otpTtl);
    _resendAt = now.add(_resendCooldown);
    _attempts = 0;
    return pending!;
  }

  Future<OtpPending> resend() async {
    await Future<void>.delayed(_mockDelay);
    if (_email == null) throw const AuthException('errors.noPendingRegistration');
    if (DateTime.now().isBefore(_resendAt)) throw const AuthException('errors.otpResendCooldown');
    return issue(name: _name ?? '', email: _email!);
  }

  /// Throws an [AuthException] unless [code] is the mock OTP.
  Future<void> check(String code) async {
    await Future<void>.delayed(_mockDelay);
    if (_email == null) throw const AuthException('errors.noPendingRegistration');
    if (_attempts >= _maxAttempts) throw const AuthException('errors.otpTooManyAttempts');
    // Mock-only: this code simulates an expired OTP so the state can be demoed.
    if (code == MockAuthService.expiredOtp || DateTime.now().isAfter(_expiresAt)) {
      throw const AuthException('errors.otpExpired');
    }
    if (code != MockAuthService.mockOtp) {
      _attempts++;
      throw AuthException(_attempts >= _maxAttempts ? 'errors.otpTooManyAttempts' : 'errors.otpInvalid');
    }
  }

  void clear() {
    _name = null;
    _email = null;
  }
}

/// Mock implementation of the auth API surface (no backend yet). Signatures
/// mirror the web app's `authService` so real calls can replace the internals.
class MockAuthService {
  static const mockOtp = '123456';
  static const expiredOtp = '000000';
  static const mockPassword = '123456';

  static const accounts = <MockUser>[
    MockUser(name: 'Sam Le', email: 'customer@example.com', role: AppRole.customer),
  ];

  final _registration = _OtpChallenge();
  final _reset = _OtpChallenge();
  bool _resetVerified = false;

  Future<MockUser> login(String email, String password) async {
    await Future<void>.delayed(_mockDelay);
    final normalized = email.trim().toLowerCase();
    for (final account in accounts) {
      if (account.email == normalized && password == mockPassword) return account;
    }
    throw const AuthException('errors.invalidCredentials');
  }

  // --- Sign-up: details -> email OTP -> account (Customer) ---
  Future<OtpPending> register({required String name, required String email}) async {
    await Future<void>.delayed(_mockDelay);
    final normalized = email.trim().toLowerCase();
    if (accounts.any((account) => account.email == normalized)) {
      throw const AuthException('errors.emailExists');
    }
    // The account is only created once the email OTP is confirmed.
    return _registration.issue(name: name.trim(), email: normalized);
  }

  OtpPending? get pendingRegistration => _registration.pending;
  Future<OtpPending> resendRegistrationCode() => _registration.resend();
  void cancelRegistration() => _registration.clear();

  Future<MockUser> verifyRegistration(String code) async {
    await _registration.check(code);
    final pending = _registration.pending!;
    _registration.clear();
    return MockUser(name: pending.name, email: pending.email, role: AppRole.customer);
  }

  // --- Forgot password: email -> OTP -> new password ---
  Future<OtpPending> requestPasswordReset(String email) async {
    await Future<void>.delayed(_mockDelay);
    _resetVerified = false;
    // No account lookup, so this never reveals whether an email exists.
    return _reset.issue(name: '', email: email.trim().toLowerCase());
  }

  OtpPending? get pendingPasswordReset => _reset.pending;
  Future<OtpPending> resendPasswordResetCode() => _reset.resend();

  Future<void> verifyPasswordResetCode(String code) async {
    await _reset.check(code);
    _resetVerified = true;
  }

  Future<void> resetPassword(String newPassword) async {
    await Future<void>.delayed(_mockDelay);
    if (!_resetVerified) throw const AuthException('errors.noPendingRegistration');
    // No-op mock: a real backend would store the new password.
    _resetVerified = false;
    _reset.clear();
  }

  void cancelPasswordReset() {
    _resetVerified = false;
    _reset.clear();
  }
}
