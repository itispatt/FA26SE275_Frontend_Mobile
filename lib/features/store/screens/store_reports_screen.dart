import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/routing/auth_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';

/// "Báo cáo" tab. Mirrors `src/pages/reports/Reports.tsx`.
///
/// The Store role has no dedicated "Hồ sơ" tab per the nav spec, so the
/// sign-out action (needed to exercise the guest/role loop while there's no
/// real auth backend) lives on this last tab instead.
class StoreReportsScreen extends StatelessWidget {
  const StoreReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.assessment_outlined, size: 40),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Đăng xuất',
                variant: AppButtonVariant.outline,
                onPressed: () {
                  AuthScope.of(context).signOut();
                  context.go(RoutePaths.guestHome);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
