import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/notifications/domain/entities/notification.dart';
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
          action: SnackBarAction(label: 'Xem', onPressed: () => _open(router, notification)),
        ),
      );
  });
}

void _open(GoRouter router, AppNotification notification) {
  unawaited(_markRead(notification));
  final refId = notification.refId;
  switch (notification.refType) {
    case NotificationRefType.order when refId != null:
      router.push(RoutePaths.customerOrderDetail, extra: refId);
    case NotificationRefType.requestQuote when refId != null:
      router.push(RoutePaths.customerRequestQuoteDetailOf(refId));
    // Comment/rating targets need a lookup to find the recipe; the
    // notifications screen already does that on tap.
    default:
      router.push(RoutePaths.customerNotifications);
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
