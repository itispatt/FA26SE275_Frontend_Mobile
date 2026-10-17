import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../constants/app_role.dart';
import '../network/api_error.dart';
import '../network/dio_client.dart';
import '../network/interceptors.dart';
import '../storage/token_storage.dart';
import '../../features/auth/domain/entities/user_account.dart';
import '../../features/auth/data/models/login_dto.dart';
import '../../features/auth/data/models/otp_pending_model.dart';
import '../../features/auth/data/models/register_dto.dart';
import '../../features/auth/data/models/reset_password_dto.dart';
import '../../features/auth/data/models/verify_otp_dto.dart';
import 'auth_exception.dart';

const _resendCooldown = Duration(seconds: 60);

/// Local-only bookkeeping for an in-progress OTP challenge (sign-up or
/// password reset): the backend doesn't report expiry/attempts-left (see
/// `src/services/authService.ts`), so this is purely a client-side resend
/// cooldown, not a source of truth about the code itself.
class _PendingChallenge {
  String? _email;
  late DateTime _resendAt;

  /// The most recently entered-and-confirmed-valid code, kept only for the
  /// password-reset flow: `/reset-password` re-checks the same code that
  /// `/forgot-password/verify` already confirmed, rather than issuing a
  /// separate reset token.
  String? _confirmedCode;

  OtpPendingModel? get pending {
    final email = _email;
    if (email == null) return null;
    return OtpPendingModel(
      email: email,
      name: '',
      expiresAt: _resendAt.add(const Duration(minutes: 5)),
      resendAvailableAt: _resendAt,
      attemptsLeft: 0,
    );
  }

  OtpPendingModel issue(String email) {
    _email = email;
    _resendAt = DateTime.now().add(_resendCooldown);
    _confirmedCode = null;
    return pending!;
  }

  void bumpResendCooldown() {
    _resendAt = DateTime.now().add(_resendCooldown);
  }

  void confirm(String code) => _confirmedCode = code;

  void clear() {
    _email = null;
    _confirmedCode = null;
  }
}

/// Class-based auth service calling the real backend
/// (`/api/v1/auth/*`, `/api/v1/users/me`). Signatures mirror the web app's
/// `authService` (`src/services/authService.ts`).
class AuthService {
  AuthService() : _dio = DioClient.instance.dio;

  final Dio _dio;
  final _tokenStorage = TokenStorage();

  final _registration = _PendingChallenge();
  final _reset = _PendingChallenge();

  Future<UserAccount> login(LoginDTO dto) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(ApiConstants.login, data: dto.toJson());
      final data = res.data!['data'] as Map<String, dynamic>;
      final accessToken = data['accessToken'] as String;
      final role = data['role'] as String?;
      if (role != 'CUSTOMER') {
        throw const AuthException('errors.notCustomerAccount');
      }
      await _tokenStorage.write(accessToken);
      // The login endpoint only returns identity + role; the full profile
      // (name, phone, ...) comes from GET /api/v1/users/me.
      final meRes = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
      final me = meRes.data!['data'] as Map<String, dynamic>;
      return UserAccount(name: me['fullName'] as String, email: me['email'] as String, role: AppRole.customer);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException('errors.invalidCredentials', message: backendErrorMessage(e));
    }
  }

  // --- Sign-up: details -> email OTP -> login separately (no auto sign-in) ---
  Future<OtpPendingModel> register(RegisterDTO dto) async {
    try {
      await _dio.post<void>(ApiConstants.register, data: dto.toJson());
      return _registration.issue(dto.email.trim().toLowerCase());
    } catch (e) {
      throw AuthException('errors.emailExists', message: backendErrorMessage(e));
    }
  }

  OtpPendingModel? get pendingRegistration => _registration.pending;

  Future<OtpPendingModel> resendRegistrationCode() async {
    final email = _registration._email;
    if (email == null) throw const AuthException('errors.noPendingRegistration');
    try {
      await _dio.post<void>(ApiConstants.resendVerification, data: {'email': email});
      _registration.bumpResendCooldown();
      return _registration.pending!;
    } catch (e) {
      throw AuthException('errors.otpResendCooldown', message: backendErrorMessage(e));
    }
  }

  void cancelRegistration() => _registration.clear();

  /// On success the account's email is verified; the backend does not sign
  /// the user in here, so the caller should navigate to login, not Customer
  /// home (mirrors the web app's `VerifyEmail.tsx`).
  Future<void> verifyRegistration(String code) async {
    final email = _registration._email;
    if (email == null) throw const AuthException('errors.noPendingRegistration');
    try {
      await _dio.post<void>(ApiConstants.verifyEmail, data: VerifyOtpDTO(email: email, code: code).toJson());
      _registration.clear();
    } catch (e) {
      throw AuthException('errors.otpInvalid', message: backendErrorMessage(e));
    }
  }

  // --- Forgot password: email -> OTP -> new password ---
  Future<OtpPendingModel> requestPasswordReset(String email) async {
    final normalized = email.trim().toLowerCase();
    try {
      await _dio.post<void>(ApiConstants.forgotPassword, data: {'email': normalized});
      // No account lookup, so this never reveals whether an email exists.
      return _reset.issue(normalized);
    } catch (e) {
      throw AuthException('errors.noPendingRegistration', message: backendErrorMessage(e));
    }
  }

  OtpPendingModel? get pendingPasswordReset => _reset.pending;

  Future<OtpPendingModel> resendPasswordResetCode() async {
    final email = _reset._email;
    if (email == null) throw const AuthException('errors.noPendingRegistration');
    try {
      await _dio.post<void>(ApiConstants.forgotPassword, data: {'email': email});
      _reset.bumpResendCooldown();
      return _reset.pending!;
    } catch (e) {
      throw AuthException('errors.otpResendCooldown', message: backendErrorMessage(e));
    }
  }

  Future<void> verifyPasswordResetCode(String code) async {
    final email = _reset._email;
    if (email == null) throw const AuthException('errors.noPendingRegistration');
    try {
      await _dio.post<void>(ApiConstants.verifyPasswordResetCode, data: VerifyOtpDTO(email: email, code: code).toJson());
      _reset.confirm(code);
    } catch (e) {
      throw AuthException('errors.otpInvalid', message: backendErrorMessage(e));
    }
  }

  Future<void> resetPassword(String newPassword) async {
    final email = _reset._email;
    final code = _reset._confirmedCode;
    if (email == null || code == null) throw const AuthException('errors.noPendingRegistration');
    try {
      await _dio.post<void>(
        ApiConstants.resetPassword,
        data: ResetPasswordDTO(email: email, code: code, newPassword: newPassword).toJson(),
      );
      _reset.clear();
    } catch (e) {
      throw AuthException('errors.noPendingRegistration', message: backendErrorMessage(e));
    }
  }

  void cancelPasswordReset() => _reset.clear();

  Future<void> logout() async {
    try {
      await _dio.post<void>(
        ApiConstants.logout,
        options: Options(extra: {isAuthRequestKey: true}, headers: {'X-Auth-Request': '1'}),
      );
    } finally {
      await _tokenStorage.clear();
    }
  }
}
