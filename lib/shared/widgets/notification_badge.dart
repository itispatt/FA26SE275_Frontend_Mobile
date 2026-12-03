import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

String _countLabel(int count) => count > 99 ? '99+' : '$count';

/// Unread count over an icon (e.g. the profile tab); hidden at 0.
class NotificationBadge extends StatelessWidget {
  const NotificationBadge({super.key, required this.count, required this.child});

  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: count > 0,
      backgroundColor: AppColors.destructive,
      label: Text(_countLabel(count)),
      child: child,
    );
  }
}

/// Inline unread count (e.g. at the end of a list row); render only when
/// [count] > 0.
class NotificationCountPill extends StatelessWidget {
  const NotificationCountPill({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: AppColors.destructive, borderRadius: BorderRadius.circular(999)),
      child: Text(
        _countLabel(count),
        style: const TextStyle(color: AppColors.destructiveForeground, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
