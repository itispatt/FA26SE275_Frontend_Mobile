import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/realtime/notification_center.dart';
import '../../core/routing/route_paths.dart';
import 'notification_badge.dart';

/// Notifications entry point for the home [AppBar]: a bell with the unread
/// count ([NotificationCenter]).
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotificationCenter.instance,
      builder: (context, _) {
        final count = NotificationCenter.instance.unreadCount;
        return IconButton(
          tooltip: count > 0 ? 'Thông báo ($count chưa đọc)' : 'Thông báo',
          onPressed: () => context.push(RoutePaths.customerNotifications),
          icon: NotificationBadge(count: count, child: const Icon(Icons.notifications_outlined)),
        );
      },
    );
  }
}
