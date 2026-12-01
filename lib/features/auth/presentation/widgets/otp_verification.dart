import 'dart:async';

import 'package:flutter/material.dart';
import '../../../../core/l10n/locale_controller.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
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
  String? _infoKey;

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

  String? get _codeError => _submitted && !_codeValid ? 'validation.otpInvalid' : null;

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _errorMessage = null;
      _infoKey = null;
    });
    if (!_codeValid) return;

    setState(() => _isVerifying = true);
    try {
      await widget.onVerify(_code.text.trim());
    } on AuthException catch (error) {
      startCooldownFrom(error);
      if (mounted) setState(() => _errorMessage = error.describe(context));
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _infoKey = null;
    });
    try {
      final pending = await widget.onResend();
      if (mounted) {
        setState(() {
          _pending = pending;
          _infoKey = 'verify.resent';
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
          _errorMessage = error.describe(context);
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
          context.tr(
            _pending.resumed ? 'verify.resumeDescription' : 'verify.description',
            params: {'email': _pending.email},
          ),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: InputDecoration(
            labelText: context.tr('verify.codeLabel'),
            errorText: _codeError != null ? context.tr(_codeError!) : null,
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
        if (_infoKey != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(context.tr(_infoKey!), style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: AppSpacing.md),
        AppButton(
          label: _isVerifying
              ? context.tr('verify.submitting')
              : cooldownLabel(context, context.tr('verify.submit')),
          isLoading: _isVerifying,
          onPressed: _isVerifying || isCoolingDown ? null : _submit,
        ),
        const SizedBox(height: AppSpacing.sm),
        TextButton(
          onPressed: canResend ? _resend : null,
          child: Text(
            canResend
                ? context.tr('verify.resend')
                : _isResending
                ? context.tr('verify.resending')
                : context.tr('verify.resendIn', params: {'time': '${remaining.inSeconds}s'}),
          ),
        ),
        TextButton(onPressed: widget.onChangeEmail, child: Text(context.tr('verify.changeEmail'))),
      ],
    );
  }
}
