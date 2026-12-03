import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import 'app_button.dart';

/// Centered icon + message (+ optional action) for a list or screen that has
/// nothing to show — empty results or a failed load — so the user never faces
/// a blank area. Same look as the existing inline empty/error states (40dp
/// icon, body text, "Thử lại" button).
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.icon,
    required this.message,
    this.iconColor = AppColors.mutedForeground,
    this.actionLabel,
    this.onAction,
  });

  /// Failed load: error icon, the message, and a "Thử lại" button.
  const StateMessage.error({super.key, required this.message, required VoidCallback onRetry})
    : icon = Icons.error_outline,
      iconColor = AppColors.destructive,
      actionLabel = 'Thử lại',
      onAction = onRetry;

  final IconData icon;
  final String message;
  final Color iconColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: iconColor),
            const SizedBox(height: AppSpacing.md),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.base),
              AppButton(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
