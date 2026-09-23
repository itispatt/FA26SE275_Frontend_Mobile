import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_role.dart';
import '../../../core/routing/auth_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';

/// Mirrors `src/pages/auth/Login.tsx`.
///
/// No real auth backend is wired up yet, so this stub lets you pick which
/// role to sign in as — that's what exercises the role-based router guard
/// and each role's bottom-nav shell. Replace with a real credential form
/// once auth is implemented.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);

    void signInAs(AppRole role, String home) {
      session.setRole(role);
      context.go(home);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.login_outlined, size: 40),
              const SizedBox(height: AppSpacing.md),
              Text('Chọn vai trò để tiếp tục', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Chưa có backend xác thực — đây là lối vào tạm thời để test điều hướng theo vai trò.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Vào với vai trò Learner',
                onPressed: () => signInAs(AppRole.learner, RoutePaths.learnerHome),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Vào với vai trò Baker',
                variant: AppButtonVariant.secondary,
                onPressed: () => signInAs(AppRole.baker, RoutePaths.bakerDashboard),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Vào với vai trò Store',
                variant: AppButtonVariant.outline,
                onPressed: () => signInAs(AppRole.store, RoutePaths.storeDashboard),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
