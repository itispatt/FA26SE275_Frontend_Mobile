import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

/// Same names and colours as the web's `StatusTone` / `STATUS_TONE_CLASS`
/// (`lib/statusStyles.ts`), so a meaning looks the same on both.
enum StatusTone { neutral, warning, info, progress, active, success, danger, returned }

/// Tinted pill with a thin border, for order and request statuses.
class StatusToneBadge extends StatelessWidget {
  const StatusToneBadge({super.key, required this.label, required this.icon, required this.tone});

  final String label;
  final IconData icon;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, border) = _colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: foreground),
            ),
          ),
        ],
      ),
    );
  }

  /// (background, foreground, border)
  (Color, Color, Color) get _colors {
    (Color, Color, Color) tinted(Color base, {double fill = 0.1, Color? text}) =>
        (base.withValues(alpha: fill), text ?? base, base.withValues(alpha: 0.3));
    return switch (tone) {
      StatusTone.neutral => (AppColors.muted, AppColors.mutedForeground, AppColors.border),
      StatusTone.warning => tinted(AppColors.warning),
      StatusTone.info => tinted(AppColors.primary),
      StatusTone.progress => tinted(AppColors.secondary, fill: 0.2, text: AppColors.secondaryForeground),
      StatusTone.active => tinted(AppColors.active),
      StatusTone.success => tinted(AppColors.success),
      StatusTone.danger => tinted(AppColors.destructive),
      StatusTone.returned => tinted(AppColors.returned),
    };
  }
}
