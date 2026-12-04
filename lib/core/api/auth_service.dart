import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../constants/app_role.dart';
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
  bool _resumed = false;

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
      resumed: _resumed,
    );
  }

  OtpPendingModel issue(String email) {
    _email = email;
    _resendAt = DateTime.now().add(_resendCooldown);
    _confirmedCode = null;
    _resumed = false;
    return pending!;
  }

  /// Picks up a challenge whose code was sent in an earlier session (e.g. the
  /// user signed up, closed the app, and came back). Resend is available
  /// immediately since the old code may already be past its 10-minute TTL.
  OtpPendingModel resume(String email) {
    _email = email;
    _resendAt = DateTime.now();
    _confirmedCode = null;
    _resumed = true;
    return pending!;
  }

  void bumpResendCooldown() {
    _resendAt = DateTime.now().add(_resendCooldown);
  }

  void confirm(String code) => _confirmedCode = code;

  void clear() {
    _email = null;
    _confirmedCode = null;
    _resumed = false;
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
        // Login already issued a refresh cookie for this staff/admin account;
        // revoke it so it can't silently restore a session on next launch.
        await _revokeSession();
        throw const AuthException('Tài khoản này không phải tài khoản khách hàng.');
      }
      await _tokenStorage.write(accessToken);
      try {
        return await _fetchMe();
      } catch (_) {
        // Don't leave a half-signed-in session behind if the profile fetch fails.
        await _revokeSession();
        rethrow;
      }
    } catch (e) {
      throw AuthException.fromError(e, 'Không thể đăng nhập.');
    }
  }

  // --- Sign-up: details -> email OTP -> login separately (no auto sign-in) ---
  Future<OtpPendingModel> register(RegisterDTO dto) async {
    try {
      await _dio.post<void>(ApiConstants.register, data: dto.toJson());
      return _registration.issue(dto.email.trim().toLowerCase());
    } catch (e) {
      throw AuthException.fromError(e, 'Không thể tạo tài khoản.');
    }
  }

  OtpPendingModel? get pendingRegistration => _registration.pending;

  /// Starts email verification for an account registered earlier — used when
  /// login returns `EMAIL_NOT_VERIFIED` or register returns
  /// `EMAIL_ALREADY_EXISTS`. Makes no request; the user enters the code they
  /// already received or taps resend.
  OtpPendingModel resumeRegistration(String email) => _registration.resume(email.trim().toLowerCase());

  Future<OtpPendingModel> resendRegistrationCode() async {
    final email = _registration._email;
    if (email == null) throw const AuthException('Không có yêu cầu nào đang chờ. Vui lòng thử lại từ đầu.');
    try {
      await _dio.post<void>(ApiConstants.resendVerification, data: {'email': email});
      _registration.bumpResendCooldown();
      return _registration.pending!;
    } catch (e) {
      throw AuthException.fromError(e, 'Không gửi lại được mã. Vui lòng thử lại.');
    }
  }

  void cancelRegistration() => _registration.clear();

  /// On success the account's email is verified; the backend does not sign
  /// the user in here, so the caller should navigate to login, not Customer
  /// home (mirrors the web app's `VerifyEmail.tsx`).
  Future<void> verifyRegistration(String code) async {
    final email = _registration._email;
    if (email == null) throw const AuthException('Không có yêu cầu nào đang chờ. Vui lòng thử lại từ đầu.');
    try {
      await _dio.post<void>(ApiConstants.verifyEmail, data: VerifyOtpDTO(email: email, code: code).toJson());
      _registration.clear();
    } catch (e) {
      throw AuthException.fromError(e, 'Không thể xác minh email.');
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
      throw AuthException.fromError(e, 'Không gửi được mã đặt lại mật khẩu. Vui lòng thử lại.');
    }
  }

  OtpPendingModel? get pendingPasswordReset => _reset.pending;

  Future<OtpPendingModel> resendPasswordResetCode() async {
    final email = _reset._email;
    if (email == null) throw const AuthException('Không có yêu cầu nào đang chờ. Vui lòng thử lại từ đầu.');
    try {
      await _dio.post<void>(ApiConstants.forgotPassword, data: {'email': email});
      _reset.bumpResendCooldown();
      return _reset.pending!;
    } catch (e) {
      throw AuthException.fromError(e, 'Không gửi lại được mã. Vui lòng thử lại.');
    }
  }

  Future<void> verifyPasswordResetCode(String code) async {
    final email = _reset._email;
    if (email == null) throw const AuthException('Không có yêu cầu nào đang chờ. Vui lòng thử lại từ đầu.');
    try {
      await _dio.post<void>(ApiConstants.verifyPasswordResetCode, data: VerifyOtpDTO(email: email, code: code).toJson());
      _reset.confirm(code);
    } catch (e) {
      throw AuthException.fromError(e, 'Không thể xác minh email.');
    }
  }

  Future<void> resetPassword(String newPassword) async {
    final email = _reset._email;
    final code = _reset._confirmedCode;
    if (email == null || code == null) throw const AuthException('Không có yêu cầu nào đang chờ. Vui lòng thử lại từ đầu.');
    try {
      await _dio.post<void>(
        ApiConstants.resetPassword,
        data: ResetPasswordDTO(email: email, code: code, newPassword: newPassword).toJson(),
      );
      _reset.clear();
    } catch (e) {
      throw AuthException.fromError(e, 'Không thể đặt lại mật khẩu. Vui lòng thử lại.');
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
      await _clearLocalSession();
    }
  }

  /// Restores the session on app launch from the persisted `refresh_token`
  /// cookie: `/refresh` for a new access token, then `/users/me`. Returns
  /// null (stay guest) when there's no valid cookie, the account isn't a
  /// Customer, or the backend is unreachable — in the last case the cookie
  /// is kept so the next launch can try again.
  Future<UserAccount?> restoreSession() async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.refresh,
        options: Options(extra: {isAuthRequestKey: true}, headers: {'X-Auth-Request': '1'}),
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      if (data['role'] != 'CUSTOMER') {
        await _revokeSession();
        return null;
      }
      await _tokenStorage.write(data['accessToken'] as String);
      return await _fetchMe();
    } catch (e) {
      await _tokenStorage.clear();
      // 401 INVALID_REFRESH_TOKEN / 403 ACCOUNT_DISABLED: the cookie is dead.
      if (e is DioException && e.response != null) {
        await DioClient.instance.cookieJar.deleteAll();
      }
      return null;
    }
  }

  // The login endpoint only returns identity + role; the full profile
  // (name, phone, ...) comes from GET /api/v1/users/me.
  Future<UserAccount> _fetchMe() async {
    final meRes = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
    final me = meRes.data!['data'] as Map<String, dynamic>;
    return UserAccount(
      id: me['id'].toString(),
      name: me['fullName'] as String,
      email: me['email'] as String,
      role: AppRole.customer,
    );
  }

  /// Best-effort server-side revoke of the current refresh cookie, then wipes
  /// local auth state regardless of whether the request succeeded.
  Future<void> _revokeSession() async {
    try {
      await logout();
    } catch (_) {
      // logout() already cleared local state in its finally block.
    }
  }

  Future<void> _clearLocalSession() async {
    await _tokenStorage.clear();
    await DioClient.instance.cookieJar.deleteAll();
  }
}
