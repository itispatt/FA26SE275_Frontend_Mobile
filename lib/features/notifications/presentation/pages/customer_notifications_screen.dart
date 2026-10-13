import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../orders/data/datasources/order_service.dart';
import '../../../recipes/data/datasources/recipe_service.dart';
import '../../data/datasources/notification_service.dart';
import '../../domain/entities/notification.dart';

class CustomerNotificationsScreen extends StatefulWidget {
  const CustomerNotificationsScreen({super.key});

  @override
  State<CustomerNotificationsScreen> createState() => _CustomerNotificationsScreenState();
}

class _CustomerNotificationsScreenState extends State<CustomerNotificationsScreen> {
  final _notificationService = NotificationService();
  final _orderService = OrderService();
  final _recipeService = RecipeService();
  List<AppNotification> _notifications = [];
  bool _isLoading = true;

  int get _unreadCount => _notifications.where((n) => !n.isRead).length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final response = await _notificationService.getAll();
    if (!mounted) return;
    setState(() {
      _notifications = response.data;
      _isLoading = false;
    });
  }

  Future<void> _markAllRead() async {
    final unread = _notifications.where((n) => !n.isRead).toList();
    for (final notification in unread) {
      final updated = await _notificationService.markRead(notification.id);
      if (!mounted) return;
      setState(() {
        final index = _notifications.indexWhere((n) => n.id == updated.id);
        if (index != -1) _notifications[index] = updated;
      });
    }
  }

  Future<void> _handleTap(AppNotification notification) async {
    if (!notification.isRead) {
      final updated = await _notificationService.markRead(notification.id);
      if (!mounted) return;
      setState(() {
        final index = _notifications.indexWhere((n) => n.id == updated.id);
        if (index != -1) _notifications[index] = updated;
      });
    }

    if (!mounted) return;
    final refId = notification.refId;
    switch (notification.refType) {
      case NotificationRefType.order:
      case NotificationRefType.shipment:
        if (refId != null) {
          final order = await _orderService.getById(refId);
          if (!mounted) return;
          context.push(RoutePaths.customerOrderDetail, extra: order);
        }
        break;
      case NotificationRefType.recipe:
        if (refId != null) {
          final recipe = await _recipeService.getById(refId);
          if (!mounted) return;
          context.push(RoutePaths.customerRecipeDetail, extra: recipe);
        }
        break;
      case NotificationRefType.system:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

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
