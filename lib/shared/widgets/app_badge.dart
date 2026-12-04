import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

/// Mirrors `src/components/ui/badge.tsx` (CVA variants: default, secondary,
/// destructive, outline, ghost).
enum AppBadgeVariant { primary, secondary, destructive, outline, ghost }

class AppBadge extends StatelessWidget {
  const AppBadge({super.key, required this.label, this.variant = AppBadgeVariant.primary, this.icon});

  final String label;
  final AppBadgeVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: variant == AppBadgeVariant.outline ? Border.all(color: AppColors.border) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: colors.foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: colors.foreground),
            ),
          ),
        ],
      ),
    );
  }

  ({Color background, Color foreground}) get _colors {
    switch (variant) {
      case AppBadgeVariant.primary:
        return (background: AppColors.primary, foreground: AppColors.primaryForeground);
      case AppBadgeVariant.secondary:
        return (background: AppColors.secondary, foreground: AppColors.secondaryForeground);
      case AppBadgeVariant.destructive:
        return (background: AppColors.destructive, foreground: AppColors.destructiveForeground);
      case AppBadgeVariant.outline:
        return (background: Colors.transparent, foreground: AppColors.foreground);
      case AppBadgeVariant.ghost:
        return (background: Colors.transparent, foreground: AppColors.foreground);
    }
  }
}
