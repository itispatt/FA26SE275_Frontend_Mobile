import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/locale_controller.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../domain/entities/user_account.dart';
import '../../data/models/otp_pending_model.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_verification.dart';

/// Sign-up step 2: verify the email with a mock OTP, then show a success
/// state with a Continue button that enters the Customer area.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  UserAccount? _verifiedUser;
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
    final session = AuthScope.of(context);
    final verified = _verifiedUser;

    if (verified != null) {
      return AuthScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.check_circle_outline, size: 48, color: AppColors.primary),
            const SizedBox(height: AppSpacing.md),
            AuthHeader(
              centered: true,
              title: context.tr('verify.successTitle'),
              description: context.tr('verify.successDescription'),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: context.tr('verify.continue'),
              onPressed: () {
                session.signIn(verified);
                context.go(RoutePaths.customerHome);
              },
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
          final user = await session.service.verifyRegistration(code);
          if (mounted) setState(() => _verifiedUser = user);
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
