import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/notifications/domain/entities/notification.dart';
import '../../features/notifications/presentation/notification_navigator.dart';
import '../network/api_error_messages.dart';
import '../api/notification_service.dart';
import '../routing/route_paths.dart';
import 'notification_center.dart';

/// Shows a snackbar for every notification pushed live by
/// [NotificationCenter], app-wide, with a "Xem" action that marks it read and
/// opens what it refers to. Call once from the app root; cancel the returned
/// subscription on dispose.
///
/// Skipped while the notifications screen itself is open — that screen
/// already inserts the new notification at the top of its list.
StreamSubscription<AppNotification> listenForLiveNotifications({
  required GoRouter router,
  required GlobalKey<ScaffoldMessengerState> messengerKey,
}) {
  return NotificationCenter.instance.incoming.listen((notification) {
    final path = router.routerDelegate.currentConfiguration.uri.path;
    if (path == RoutePaths.customerNotifications) return;
    final messenger = messengerKey.currentState;
    if (messenger == null) return;

    final title = notification.title.isEmpty ? 'Bạn có thông báo mới' : notification.title;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (notification.content.isNotEmpty)
                Text(notification.content, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
          action: SnackBarAction(label: 'Xem', onPressed: () => _open(router, messengerKey, notification)),
        ),
      );
  });
}

/// Same target as tapping it on the notifications screen; falls back to that
/// screen when there is nothing specific to open.
Future<void> _open(
  GoRouter router,
  GlobalKey<ScaffoldMessengerState> messengerKey,
  AppNotification notification,
) async {
  unawaited(_markRead(notification));
  try {
    final opened = await openNotificationTarget(router, notification);
    if (!opened) router.push(RoutePaths.customerNotifications);
  } catch (e) {
    messengerKey.currentState?.showSnackBar(
      SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể mở nội dung thông báo.'))),
    );
  }
}

Future<void> _markRead(AppNotification notification) async {
  if (notification.isRead) return;
  try {
    await NotificationService().markRead(notification.id);
    NotificationCenter.instance.markedRead();
  } catch (_) {
    // The badge stays as is; the next count refresh corrects it.
  }
}
