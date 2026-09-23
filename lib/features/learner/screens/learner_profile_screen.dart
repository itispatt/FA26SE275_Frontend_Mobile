import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/routing/auth_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';

/// "Hồ sơ" tab. Mirrors `src/pages/profile/Profile.tsx`.
class LearnerProfileScreen extends StatelessWidget {
  const LearnerProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hồ sơ')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.person_outline, size: 40),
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
