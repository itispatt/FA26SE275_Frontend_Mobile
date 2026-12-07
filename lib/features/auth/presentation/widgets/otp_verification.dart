import 'dart:async';

import 'package:flutter/material.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../core/api/auth_exception.dart';
import '../../data/models/otp_pending_model.dart';
import 'rate_limit_cooldown.dart';

/// Shared OTP step for sign-up and password reset: a 6-digit code field with
/// a resend cooldown, mirroring the web app's OTP widget. The caller owns
/// what happens on success/resend/change-email so this stays mock-agnostic.
class OtpVerification extends StatefulWidget {
  const OtpVerification({
    super.key,
    required this.initialPending,
    required this.getPending,
    required this.onVerify,
    required this.onResend,
    required this.onChangeEmail,
  });

  final OtpPendingModel initialPending;
  final OtpPendingModel? Function() getPending;
  final Future<void> Function(String code) onVerify;
  final Future<OtpPendingModel> Function() onResend;
  final VoidCallback onChangeEmail;

  @override
  State<OtpVerification> createState() => _OtpVerificationState();
}

class _OtpVerificationState extends State<OtpVerification> with RateLimitCooldown {
  final _code = TextEditingController();
  Timer? _ticker;
  late OtpPendingModel _pending;
  bool _isVerifying = false;
  bool _isResending = false;
  bool _submitted = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _pending = widget.initialPending;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    super.dispose();
  }

  Duration get _resendRemaining {
    final remaining = _pending.resendAvailableAt.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  static final _codePattern = RegExp(r'^\d{6}$');

  bool get _codeValid => _codePattern.hasMatch(_code.text.trim());

  String? get _codeError => _submitted && !_codeValid ? 'Vui lòng nhập đủ mã gồm 6 chữ số.' : null;

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    if (!_codeValid) return;

    setState(() => _isVerifying = true);
    try {
      await widget.onVerify(_code.text.trim());
    } on AuthException catch (error) {
      startCooldownFrom(error);
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _infoMessage = null;
    });
    try {
      final pending = await widget.onResend();
      if (mounted) {
        setState(() {
          _pending = pending;
          _infoMessage = 'Đã gửi mã mới.';
        });
      }
    } on AuthException catch (error) {
      final retryAfter = error.retryAfter;
      if (mounted) {
        setState(() {
          // Reuse the resend countdown for the backend's Retry-After.
          if (error.isRateLimited && retryAfter != null) {
            _pending = _pending.withResendAvailableAt(DateTime.now().add(retryAfter));
          }
          _errorMessage = error.message;
        });
      }
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _resendRemaining;
    final canResend = remaining == Duration.zero && !_isResending;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _pending.resumed
              ? '${_pending.email} chưa được xác minh. Nhập mã đã gửi trước đó hoặc bấm "Gửi lại mã" để nhận mã mới.'
              : 'Chúng tôi đã gửi mã gồm 6 chữ số tới ${_pending.email}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        AppInput(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          label: 'Mã xác minh',
          hintText: '123456',
          errorText: _codeError,
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        if (_infoMessage != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(_infoMessage!, style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: _isVerifying
              ? 'Đang xác minh…'
              : cooldownLabel('Xác minh email'),
          isLoading: _isVerifying,
          onPressed: _isVerifying || isCoolingDown ? null : _submit,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: canResend ? _resend : null,
          child: Text(
            canResend
                ? 'Gửi lại mã'
                : _isResending
                ? 'Đang gửi…'
                : 'Gửi lại mã sau ${remaining.inSeconds}s',
          ),
        ),
        TextButton(onPressed: widget.onChangeEmail, child: Text('Đổi email')),
      ],
    );
  }
}
