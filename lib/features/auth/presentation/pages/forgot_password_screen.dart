import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/api/auth_exception.dart';
import '../../data/models/otp_pending_model.dart';
import '../../../../shared/widgets/confirm_discard.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_verification.dart';
import '../widgets/rate_limit_cooldown.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

enum _Step { email, otp, newPassword, done }

/// Mirrors `src/pages/auth/ForgotPassword.tsx`: email -> OTP ->
/// new password -> done, backed by [AuthService]'s real
/// `/forgot-password` -> `/forgot-password/verify` -> `/reset-password` flow.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> with RateLimitCooldown {
  final _email = TextEditingController();
  final _newPassword = TextEditingController();
  _Step _step = _Step.email;
  OtpPendingModel? _pending;
  bool _isSubmitting = false;
  bool _submitted = false;
  String? _errorMessage;

  @override
  void dispose() {
    _email.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  String? get _emailError =>
      _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'Vui lòng nhập địa chỉ email hợp lệ.' : null;
  String? get _passwordError => _submitted && (_newPassword.text.length < 8 || _newPassword.text.length > 72) ? 'Mật khẩu phải có từ 8 đến 72 ký tự.' : null;

  Future<void> _requestCode() async {
    setState(() {
      _submitted = true;
      _errorMessage = null;
    });
    if (_emailError != null) return;

    final session = AuthScope.of(context);
    setState(() => _isSubmitting = true);
    try {
      final pending = await session.service.requestPasswordReset(_email.text.trim());
      if (mounted) {
        setState(() {
          _pending = pending;
          _step = _Step.otp;
          _submitted = false;
        });
      }
    } on AuthException catch (error) {
      startCooldownFrom(error);
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _submitNewPassword() async {
    setState(() {
      _submitted = true;
      _errorMessage = null;
    });
    if (_passwordError != null) return;

    final session = AuthScope.of(context);
    setState(() => _isSubmitting = true);
    try {
      await session.service.resetPassword(_newPassword.text);
      if (mounted) setState(() => _step = _Step.done);
    } on AuthException catch (error) {
      if (!mounted) return;
      if (error.code == 'INVALID_PASSWORD_RESET_CODE') {
        // The code expired (10 min from sending) while the user was choosing
        // a password: start over from the email step with a fresh code.
        session.service.cancelPasswordReset();
        setState(() {
          _step = _Step.email;
          _pending = null;
          _submitted = false;
          _newPassword.clear();
          _errorMessage = 'Mã đã hết hạn hoặc không còn hợp lệ. Vui lòng yêu cầu mã mới.';
        });
        return;
      }
      startCooldownFrom(error);
      setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reached with `go`, so there is no stack to pop: Back steps through the
    // flow itself.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: _buildContent(context),
    );
  }

  Future<void> _handleBack() async {
    if (_isSubmitting) return;
    switch (_step) {
      case _Step.email:
      case _Step.done:
        context.go(RoutePaths.login);
      case _Step.otp:
        _restartFromEmail();
      case _Step.newPassword:
        // The code is already used up on this step, so going back means
        // requesting a new one.
        final discard = await confirmDiscard(
          context,
          title: 'Bỏ đặt lại mật khẩu?',
          message: 'Bạn sẽ phải yêu cầu mã xác minh mới.',
        );
        if (discard && mounted) _restartFromEmail();
    }
  }

  void _restartFromEmail() {
    AuthScope.of(context).service.cancelPasswordReset();
    setState(() {
      _step = _Step.email;
      _pending = null;
      _submitted = false;
      _errorMessage = null;
      _newPassword.clear();
    });
  }

  Widget _buildContent(BuildContext context) {
    final session = AuthScope.of(context);

    switch (_step) {
      case _Step.email:
        return AuthScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(title: 'Quên mật khẩu', description: 'Nhập email của bạn, chúng tôi sẽ gửi mã xác minh.'),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'Email',
                  errorText: _emailError,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: _isSubmitting
                    ? 'Đang gửi…'
                    : cooldownLabel('Gửi mã'),
                isLoading: _isSubmitting,
                onPressed: _isSubmitting || isCoolingDown ? null : _requestCode,
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: TextButton(
                  onPressed: () => context.go(RoutePaths.login),
                  child: Text('Quay lại đăng nhập'),
                ),
              ),
            ],
          ),
        );

      case _Step.otp:
        final pending = _pending;
        if (pending == null) return const SizedBox.shrink();
        return AuthScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(title: 'Kiểm tra email của bạn'),
              const SizedBox(height: AppSpacing.lg),
              OtpVerification(
                initialPending: pending,
                getPending: () => session.service.pendingPasswordReset,
                onVerify: (code) async {
                  await session.service.verifyPasswordResetCode(code);
                  if (mounted) setState(() => _step = _Step.newPassword);
                },
                onResend: session.service.resendPasswordResetCode,
                onChangeEmail: _restartFromEmail,
              ),
            ],
          ),
        );

      case _Step.newPassword:
        return AuthScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(
                title: 'Tạo mật khẩu mới',
                description: 'Chọn mật khẩu mới cho tài khoản của bạn.',
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _newPassword,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Mật khẩu mới',
                  errorText: _passwordError,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: AppSpacing.md),
              AppButton(
                label: _isSubmitting
                    ? 'Đang đặt lại…'
                    : cooldownLabel('Đặt lại mật khẩu'),
                isLoading: _isSubmitting,
                onPressed: _isSubmitting || isCoolingDown ? null : _submitNewPassword,
              ),
            ],
          ),
        );

      case _Step.done:
        return AuthScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.check_circle_outline, size: 48, color: AppColors.primary),
              const SizedBox(height: AppSpacing.md),
              AuthHeader(
                centered: true,
                title: 'Đã đặt lại mật khẩu',
                description: 'Mật khẩu của bạn đã được cập nhật. Bạn có thể đăng nhập ngay.',
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Quay lại đăng nhập',
                onPressed: () => context.go(RoutePaths.login),
              ),
            ],
          ),
        );
    }
  }
}
