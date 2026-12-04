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

/// Small dot over an icon while there is anything unread (bottom nav).
class NotificationDot extends StatelessWidget {
  const NotificationDot({super.key, required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: visible,
      smallSize: 8,
      backgroundColor: AppColors.destructive,
      child: child,
    );
  }
}
