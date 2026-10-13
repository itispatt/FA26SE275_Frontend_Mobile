import 'package:dio/dio.dart';
import '../../../../core/constants/app_role.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/user_account.dart';
import '../models/login_dto.dart';
import '../models/otp_pending_model.dart';
import '../models/register_dto.dart';
import '../models/user_account_model.dart';
import 'auth_exception.dart';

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

  OtpPendingModel? get pending {
    final email = _email;
    if (email == null) return null;
    return OtpPendingModel(
      email: email,
      name: _name ?? '',
      expiresAt: _expiresAt,
      resendAvailableAt: _resendAt,
      attemptsLeft: (_maxAttempts - _attempts).clamp(0, _maxAttempts),
    );
  }

  OtpPendingModel issue({required String name, required String email}) {
    final now = DateTime.now();
    _name = name;
    _email = email;
    _expiresAt = now.add(_otpTtl);
    _resendAt = now.add(_resendCooldown);
    _attempts = 0;
    return pending!;
  }

  Future<OtpPendingModel> resend() async {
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
    if (code == AuthService.expiredOtp || DateTime.now().isAfter(_expiresAt)) {
      throw const AuthException('errors.otpExpired');
    }
    if (code != AuthService.mockOtp) {
      _attempts++;
      throw AuthException(_attempts >= _maxAttempts ? 'errors.otpTooManyAttempts' : 'errors.otpInvalid');
    }
  }

  void clear() {
    _name = null;
    _email = null;
  }
}

/// Class-based auth service. Mock-backed until a real backend exists — each
/// method has a `// TODO` marking the real Dio call. Signatures mirror the
/// web app's `authService` so real calls can replace the internals.
class AuthService {
  AuthService() : _dio = DioClient.instance.dio;

  // ignore: unused_field
  final Dio _dio;

  static const mockOtp = '123456';
  static const expiredOtp = '000000';
  static const mockPassword = '123456';

  static const accounts = <UserAccountModel>[
    UserAccountModel(name: 'Sam Le', email: 'customer@example.com', role: AppRole.customer),
  ];

  final _registration = _OtpChallenge();
  final _reset = _OtpChallenge();
  bool _resetVerified = false;

  Future<UserAccount> login(LoginDTO dto) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.login, data: dto.toJson());`
      await Future<void>.delayed(_mockDelay);
      final normalized = dto.email.trim().toLowerCase();
      for (final account in accounts) {
        if (account.email == normalized && dto.password == mockPassword) return account.toEntity();
      }
      throw const AuthException('errors.invalidCredentials');
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.invalidCredentials');
    }
  }

  // --- Sign-up: details -> email OTP -> account (Customer) ---
  Future<OtpPendingModel> register(RegisterDTO dto) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.register, data: dto.toJson());`
      await Future<void>.delayed(_mockDelay);
      final normalized = dto.email.trim().toLowerCase();
      if (accounts.any((account) => account.email == normalized)) {
        throw const AuthException('errors.emailExists');
      }
      // The account is only created once the email OTP is confirmed.
      return _registration.issue(name: dto.name.trim(), email: normalized);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.emailExists');
    }
  }

  OtpPendingModel? get pendingRegistration => _registration.pending;

  Future<OtpPendingModel> resendRegistrationCode() async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.resendRegistrationCode);`
      return await _registration.resend();
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.otpResendCooldown');
    }
  }

  void cancelRegistration() => _registration.clear();

  Future<UserAccount> verifyRegistration(String code) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.verifyRegistration, data: VerifyOtpDTO(email: pendingRegistration!.email, code: code).toJson());`
      await _registration.check(code);
      final pending = _registration.pending!;
      _registration.clear();
      return UserAccountModel(name: pending.name, email: pending.email, role: AppRole.customer).toEntity();
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.otpInvalid');
    }
  }

  // --- Forgot password: email -> OTP -> new password ---
  Future<OtpPendingModel> requestPasswordReset(String email) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.requestPasswordReset, data: {'email': email});`
      await Future<void>.delayed(_mockDelay);
      _resetVerified = false;
      // No account lookup, so this never reveals whether an email exists.
      return _reset.issue(name: '', email: email.trim().toLowerCase());
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.noPendingRegistration');
    }
  }

  OtpPendingModel? get pendingPasswordReset => _reset.pending;

  Future<OtpPendingModel> resendPasswordResetCode() async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.resendPasswordResetCode);`
      return await _reset.resend();
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.otpResendCooldown');
    }
  }

  Future<void> verifyPasswordResetCode(String code) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.verifyPasswordResetCode, data: VerifyOtpDTO(email: pendingPasswordReset!.email, code: code).toJson());`
      await _reset.check(code);
      _resetVerified = true;
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.otpInvalid');
    }
  }

  Future<void> resetPassword(String newPassword) async {
    try {
      // TODO: replace with `final res = await _dio.post(ApiConstants.resetPassword, data: ResetPasswordDTO(email: pendingPasswordReset!.email, newPassword: newPassword).toJson());`
      await Future<void>.delayed(_mockDelay);
      if (!_resetVerified) throw const AuthException('errors.noPendingRegistration');
      // No-op mock: a real backend would store the new password.
      _resetVerified = false;
      _reset.clear();
    } catch (e) {
      if (e is AuthException) rethrow;
      throw const AuthException('errors.noPendingRegistration');
    }
  }

  void cancelPasswordReset() {
    _resetVerified = false;
    _reset.clear();
  }
}
