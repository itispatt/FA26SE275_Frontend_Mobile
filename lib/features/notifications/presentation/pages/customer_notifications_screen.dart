import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/api/notification_service.dart';
import '../../domain/entities/notification.dart';

class CustomerNotificationsScreen extends StatefulWidget {
  const CustomerNotificationsScreen({super.key});

  @override
  State<CustomerNotificationsScreen> createState() => _CustomerNotificationsScreenState();
}

class _CustomerNotificationsScreenState extends State<CustomerNotificationsScreen> {
  final _notificationService = NotificationService();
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
    await _notificationService.markAllRead();
    if (!mounted) return;
    setState(() {
      _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
    });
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
        if (refId != null) {
          context.push(RoutePaths.customerOrderDetail, extra: refId);
        }
        break;
      case NotificationRefType.comment:
        if (refId != null) {
          final recipeId = await _recipeService.getCommentRecipeId(refId);
          if (!mounted || recipeId.isEmpty) return;
          final recipe = await _recipeService.getById(recipeId);
          if (!mounted) return;
          context.push(RoutePaths.customerRecipeDetail, extra: recipe);
        }
        break;
      case NotificationRefType.rating:
        if (refId != null) {
          final recipeId = await _recipeService.getRatingRecipeId(refId);
          if (!mounted || recipeId.isEmpty) return;
          final recipe = await _recipeService.getById(recipeId);
          if (!mounted) return;
          context.push(RoutePaths.customerRecipeDetail, extra: recipe);
        }
        break;
      case NotificationRefType.requestQuote:
        context.push(RoutePaths.customerRequestQuote);
        break;
      case NotificationRefType.product:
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
        title: Text('Thông báo ($_unreadCount)'),
        actions: [
          TextButton(onPressed: _unreadCount == 0 ? null : _markAllRead, child: const Text('Đánh dấu đã đọc tất cả')),
        ],
      ),
      body: _notifications.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.notifications_none, size: 40, color: AppColors.mutedForeground),
                  const SizedBox(height: AppSpacing.md),
                  Text('Không có thông báo', style: theme.bodyMedium),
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
                      notification.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: notification.isRead ? FontWeight.normal : FontWeight.w600),
                    ),
                    subtitle: Text(notification.content, maxLines: 2, overflow: TextOverflow.ellipsis),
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
      case NotificationRefType.comment:
        return Icons.comment_outlined;
      case NotificationRefType.rating:
        return Icons.star_outline;
      case NotificationRefType.requestQuote:
        return Icons.request_quote_outlined;
      case NotificationRefType.product:
        return Icons.notifications_outlined;
    }
  }
}
