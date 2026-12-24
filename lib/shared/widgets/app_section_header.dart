import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// Heading of a section on a screen: title (titleLarge), an optional "(count)", a muted subtitle line
/// and an optional trailing text action such as "Xem tất cả".
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({super.key, required this.title, this.count, this.subtitle, this.actionLabel, this.onAction});

  final String title;

  /// Shown muted after the title, e.g. "(12)". Null hides it (also while the list is loading).
  final int? count;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(child: Text(title, style: theme.titleLarge)),
            if (count != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Text('($count)', style: theme.titleMedium?.copyWith(color: AppColors.mutedForeground)),
            ],
          ],
        ),
        if (subtitle != null) Text(subtitle!, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
      ],
    );
    if (actionLabel == null) return heading;
    return Row(
      children: [
        Expanded(child: heading),
        TextButton(
          onPressed: onAction,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Text(actionLabel!), const Icon(Icons.chevron_right, size: 18)],
          ),
        ),
      ],
    );
  }
}
