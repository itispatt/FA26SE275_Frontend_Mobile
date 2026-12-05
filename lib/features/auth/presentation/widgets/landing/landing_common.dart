import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/routing/route_paths.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radius.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../shared/widgets/app_button.dart';

/// Shows the "Cộng đồng nói gì" section (newest real recipe comments).
/// Turn off for a demo if the BE still holds test comments.
const bool kLandingShowCommunity = true;

/// Height of every landing CTA: 48dp minimum touch target.
const double kLandingCtaHeight = 48;

/// Section title + optional one-line subtitle, shared by every section so
/// spacing and hierarchy stay identical down the page.
class LandingSectionHeader extends StatelessWidget {
  const LandingSectionHeader({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: theme.headlineSmall)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(subtitle!, style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground)),
          ],
        ],
      ),
    );
  }
}

/// Full-width CTA at the landing's 48dp height.
class LandingCtaButton extends StatelessWidget {
  const LandingCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
  });

  final String label;
  final VoidCallback onPressed;
  final AppButtonVariant variant;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: kLandingCtaHeight,
      child: AppButton(label: label, onPressed: onPressed, variant: variant, size: AppButtonSize.lg),
    );
  }
}

/// Bottom sheet shown when a guest taps content that needs an account
/// (a recipe, a category). [reason] says what they were trying to open.
Future<void> showLandingLoginPrompt(BuildContext context, {required String reason}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xxl)),
    ),
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext).textTheme;
      void goTo(String path) {
        Navigator.of(sheetContext).pop();
        context.go(path);
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: AppColors.primaryContainer, shape: BoxShape.circle),
                child: const Icon(Icons.lock_open_rounded, color: AppColors.primary, size: 28),
              ),
              const SizedBox(height: AppSpacing.base),
              Text('Đăng nhập để tiếp tục', style: theme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xs),
              Text(
                reason,
                style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              LandingCtaButton(label: 'Đăng ký miễn phí', onPressed: () => goTo(RoutePaths.register)),
              const SizedBox(height: AppSpacing.sm),
              LandingCtaButton(
                label: 'Tôi đã có tài khoản',
                variant: AppButtonVariant.outline,
                onPressed: () => goTo(RoutePaths.login),
              ),
            ],
          ),
        ),
      );
    },
  );
}
