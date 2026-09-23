import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

/// Mirrors `src/components/ui/button.tsx` (shadcn Button + CVA variants).
enum AppButtonVariant { primary, secondary, outline, ghost, destructive }

enum AppButtonSize { sm, md, lg }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.icon,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final Widget? icon;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final content = isLoading
        ? SizedBox(
            height: 16,
            width: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: _foreground),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[icon!, const SizedBox(width: AppSpacing.xs)],
              Text(label),
            ],
          );

    final style = ButtonStyle(
      backgroundColor: WidgetStatePropertyAll(_background),
      foregroundColor: WidgetStatePropertyAll(_foreground),
      overlayColor: WidgetStatePropertyAll(_foreground.withValues(alpha: 0.08)),
      side: variant == AppButtonVariant.outline
          ? const WidgetStatePropertyAll(BorderSide(color: AppColors.border))
          : null,
      padding: WidgetStatePropertyAll(_padding),
      minimumSize: WidgetStatePropertyAll(Size(0, _height)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      elevation: const WidgetStatePropertyAll(0),
    );

    return ElevatedButton(onPressed: isLoading ? null : onPressed, style: style, child: content);
  }

  Color get _background {
    switch (variant) {
      case AppButtonVariant.primary:
        return AppColors.primary;
      case AppButtonVariant.secondary:
        return AppColors.secondary;
      case AppButtonVariant.outline:
      case AppButtonVariant.ghost:
        return Colors.transparent;
      case AppButtonVariant.destructive:
        return AppColors.destructive;
    }
  }

  Color get _foreground {
    switch (variant) {
      case AppButtonVariant.primary:
        return AppColors.primaryForeground;
      case AppButtonVariant.secondary:
        return AppColors.secondaryForeground;
      case AppButtonVariant.outline:
      case AppButtonVariant.ghost:
        return AppColors.foreground;
      case AppButtonVariant.destructive:
        return AppColors.destructiveForeground;
    }
  }

  double get _height {
    switch (size) {
      case AppButtonSize.sm:
        return 32;
      case AppButtonSize.md:
        return 36;
      case AppButtonSize.lg:
        return 40;
    }
  }

  EdgeInsets get _padding {
    switch (size) {
      case AppButtonSize.sm:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.md);
      case AppButtonSize.md:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.base);
      case AppButtonSize.lg:
        return const EdgeInsets.symmetric(horizontal: AppSpacing.lg);
    }
  }
}
