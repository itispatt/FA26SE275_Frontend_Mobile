import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

enum AppIconCircleSize { sm, md, lg }

enum AppIconCircleTone { muted, mutedPrimary, primary }

/// Decorative round icon badge (list rows, empty states). Same sizes and tones as the web's `IconCircle`.
/// Not for avatars — use [UserAvatar].
class AppIconCircle extends StatelessWidget {
  const AppIconCircle({super.key, required this.icon, this.size = AppIconCircleSize.md, this.tone = AppIconCircleTone.muted});

  final IconData icon;
  final AppIconCircleSize size;
  final AppIconCircleTone tone;

  @override
  Widget build(BuildContext context) {
    final (diameter, iconSize) = switch (size) {
      AppIconCircleSize.sm => (36.0, 16.0),
      AppIconCircleSize.md => (40.0, 20.0),
      AppIconCircleSize.lg => (48.0, 24.0),
    };
    final (background, foreground) = switch (tone) {
      AppIconCircleTone.muted => (AppColors.muted, AppColors.mutedForeground),
      AppIconCircleTone.mutedPrimary => (AppColors.muted, AppColors.primary),
      AppIconCircleTone.primary => (AppColors.primary.withValues(alpha: 0.1), AppColors.primary),
    };
    return ExcludeSemantics(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: iconSize, color: foreground),
      ),
    );
  }
}
