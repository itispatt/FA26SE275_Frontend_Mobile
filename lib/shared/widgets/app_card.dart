import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

/// Mirrors `src/components/ui/card.tsx` (Card / CardHeader / CardTitle /
/// CardDescription / CardContent / CardFooter).
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding, this.onTap});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  /// Shared across every [AppCard] instance (most cards push a route on tap)
  /// so a fast double-tap doesn't fire [onTap] twice before the first
  /// navigation lands — go_router/Navigator then builds two pages with the
  /// same key and hits a `'!keyReservation.contains(key)'` assertion.
  static DateTime? _lastTapAt;

  void _handleTap() {
    final now = DateTime.now();
    final last = _lastTapAt;
    if (last != null && now.difference(last) < const Duration(milliseconds: 500)) return;
    _lastTapAt = now;
    onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding ?? const EdgeInsets.all(AppSpacing.base),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.border),
      ),
      // Material ancestor so nested ListTile/InkWell ink effects (e.g. the
      // Profile "Account" list) paint instead of being swallowed by the
      // DecoratedBox above them.
      child: Material(color: Colors.transparent, child: child),
    );

    if (onTap == null) return card;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: card,
      ),
    );
  }
}

class AppCardHeader extends StatelessWidget {
  const AppCardHeader({super.key, required this.title, this.description, this.action});

  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              if (description != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(description!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        ?action,
      ],
    );
  }
}
