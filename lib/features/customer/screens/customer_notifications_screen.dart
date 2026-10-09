import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/notification.dart';
import '../../../core/models/order.dart';
import '../../../core/models/recipe.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';

class CustomerNotificationsScreen extends StatefulWidget {
  const CustomerNotificationsScreen({super.key});

  @override
  State<CustomerNotificationsScreen> createState() => _CustomerNotificationsScreenState();
}

class _CustomerNotificationsScreenState extends State<CustomerNotificationsScreen> {
  late List<AppNotification> _notifications = List.of(mockNotifications);

  int get _unreadCount => _notifications.where((n) => !n.isRead).length;

  void _markAllRead() {
    setState(() => _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList());
  }

  void _handleTap(AppNotification notification) {
    setState(() {
      final index = _notifications.indexWhere((n) => n.id == notification.id);
      if (index != -1) _notifications[index] = notification.copyWith(isRead: true);
    });

    switch (notification.refType) {
      case NotificationRefType.order:
      case NotificationRefType.shipment:
        final order = mockOrders.cast<Order?>().firstWhere((o) => o?.id == notification.refId, orElse: () => null);
        if (order != null) context.push(RoutePaths.customerOrderDetail, extra: order);
        break;
      case NotificationRefType.recipe:
        final recipe = mockRecipes.cast<Recipe?>().firstWhere((r) => r?.id == notification.refId, orElse: () => null);
        if (recipe != null) context.push(RoutePaths.customerRecipeDetail, extra: recipe);
        break;
      case NotificationRefType.system:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('Notifications ($_unreadCount)'),
        actions: [
          TextButton(onPressed: _unreadCount == 0 ? null : _markAllRead, child: const Text('Mark all read')),
        ],
      ),
      body: _notifications.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.notifications_none, size: 40, color: AppColors.mutedForeground),
                  const SizedBox(height: AppSpacing.md),
                  Text('No notifications', style: theme.bodyMedium),
                ],
              ),
            )
          : ListView.separated(
              itemCount: _notifications.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
              itemBuilder: (context, index) {
                final notification = _notifications[index];
                return Container(
                  color: notification.isRead ? Colors.transparent : AppColors.primary.withValues(alpha: 0.05),
                  child: ListTile(
                    onTap: () => _handleTap(notification),
                    leading: CircleAvatar(
                      backgroundColor: AppColors.muted,
                      child: Icon(_iconFor(notification.refType), size: 20, color: AppColors.primary),
                    ),
                    title: Text(
                      notification.content,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: notification.isRead ? FontWeight.normal : FontWeight.w600),
                    ),
                    trailing: notification.isRead
                        ? null
                        : const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Icon(Icons.circle, size: 8, color: AppColors.primary),
                          ),
                  ),
                );
              },
            ),
    );
  }

  IconData _iconFor(NotificationRefType type) {
    switch (type) {
      case NotificationRefType.order:
        return Icons.shopping_bag_outlined;
      case NotificationRefType.shipment:
        return Icons.local_shipping_outlined;
      case NotificationRefType.recipe:
        return Icons.restaurant_menu_outlined;
      case NotificationRefType.system:
        return Icons.notifications_outlined;
    }
  }
}
