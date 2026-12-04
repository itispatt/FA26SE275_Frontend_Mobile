import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/models/otp_pending_model.dart';
import '../../../../shared/widgets/back_to.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_verification.dart';

/// Sign-up step 2: verify the email with the OTP the backend sent, then show
/// a success state with a Continue button. The backend doesn't sign the
/// user in here (no token is returned), so Continue goes to login, not
/// Customer home — mirrors the web app's `VerifyEmail.tsx`.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _verified = false;
  OtpPendingModel? _initialPending;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Snapshot once: verifying clears the stored sign-up, and the success
    // state must not bounce back to /register while it is showing.
    if (!_loaded) {
      _loaded = true;
      _initialPending = AuthScope.of(context).service.pendingRegistration;
      if (_initialPending == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) context.go(RoutePaths.register);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Auth screens are reached with `go`, so there is no stack to pop.
    return BackTo(
      path: _verified ? RoutePaths.login : RoutePaths.register,
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final session = AuthScope.of(context);

    if (_verified) {
      return AuthScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.check_circle_outline, size: 48, color: AppColors.primary),
            const SizedBox(height: AppSpacing.md),
            AuthHeader(
              centered: true,
              title: 'Đã xác minh email!',
              description: 'Email của bạn đã được xác minh thành công.',
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Tiếp tục',
              onPressed: () => context.go(RoutePaths.login),
            ),
          ],
        ),
      );
    }

    final pending = _initialPending;
    if (pending == null) return const SizedBox.shrink();

    return AuthScaffold(
      child: OtpVerification(
        initialPending: pending,
        getPending: () => session.service.pendingRegistration,
        onVerify: (code) async {
          await session.service.verifyRegistration(code);
          if (mounted) setState(() => _verified = true);
        },
        onResend: session.service.resendRegistrationCode,
        onChangeEmail: () {
          session.service.cancelRegistration();
          context.go(RoutePaths.register);
        },
      ),
    );
  }
}
