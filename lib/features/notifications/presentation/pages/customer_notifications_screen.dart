import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/api/notification_service.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/realtime/notification_center.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../domain/entities/notification.dart';
import '../../../quotes/domain/entities/quote_request.dart';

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
  String? _error;

  final _center = NotificationCenter.instance;
  StreamSubscription<AppNotification>? _liveSubscription;
  StreamSubscription<void>? _reconnectSubscription;

  /// The backend's total (`unread-count`), not just the unread ones among the
  /// loaded page; falls back to the loaded page if that is higher (e.g. the
  /// count request failed).
  int get _unreadCount {
    final loaded = _notifications.where((n) => !n.isRead).length;
    return _center.unreadCount > loaded ? _center.unreadCount : loaded;
  }

  @override
  void initState() {
    super.initState();
    _center.addListener(_onCenterChanged);
    // Pushed while this screen is open: show it on top right away.
    _liveSubscription = _center.incoming.listen((n) {
      if (!mounted || _notifications.any((e) => e.id == n.id)) return;
      setState(() => _notifications = [n, ..._notifications]);
    });
    // The socket doesn't replay what was pushed while it was down: catch up
    // from REST after every (re)connect, keeping the current list on screen.
    _reconnectSubscription = _center.connected.listen((_) {
      if (mounted && !_isLoading) _load(silent: true);
    });
    _load();
  }

  @override
  void dispose() {
    _center.removeListener(_onCenterChanged);
    _liveSubscription?.cancel();
    _reconnectSubscription?.cancel();
    super.dispose();
  }

  void _onCenterChanged() {
    if (mounted) setState(() {});
  }

  /// [silent] refreshes in place (no spinner, errors ignored) — used to
  /// catch up after a socket reconnect.
  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final response = await _notificationService.getAll();
      // Keep the badge in step with what this screen shows.
      unawaited(_center.refreshUnreadCount());
      if (!mounted) return;
      setState(() {
        _notifications = response.data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _isLoading = false;
        _error = displayErrorMessage(e, fallback: 'Không thể tải thông báo.');
      });
    }
  }

  void _showError(Object e, String fallback) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: fallback))));
  }

  Future<void> _markAllRead() async {
    try {
      await _notificationService.markAllRead();
      _center.markedAllRead();
      if (!mounted) return;
      setState(() {
        _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
      });
    } catch (e) {
      if (!mounted) return;
      _showError(e, 'Không thể đánh dấu đã đọc.');
    }
  }

  Future<void> _handleTap(AppNotification notification) async {
    if (!notification.isRead) {
      // Marking as read is a side effect — if it fails, still open the
      // target instead of leaving the tap with no response.
      try {
        final updated = await _notificationService.markRead(notification.id);
        _center.markedRead();
        if (!mounted) return;
        setState(() {
          final index = _notifications.indexWhere((n) => n.id == updated.id);
          if (index != -1) _notifications[index] = updated;
        });
      } catch (_) {}
    }

    if (!mounted) return;
    try {
      await _openTarget(notification);
    } catch (e) {
      if (!mounted) return;
      _showError(e, 'Không thể mở nội dung thông báo.');
    }
  }

  Future<void> _openTarget(AppNotification notification) async {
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
          // The detail screen loads `GET /recipes/{id}` itself from the id.
          context.push(RoutePaths.customerRecipeDetail, extra: recipeId);
        }
        break;
      case NotificationRefType.rating:
        if (refId != null) {
          final recipeId = await _recipeService.getRatingRecipeId(refId);
          if (!mounted || recipeId.isEmpty) return;
          context.push(RoutePaths.customerRecipeDetail, extra: recipeId);
        }
        break;
      case NotificationRefType.requestQuote:
        if (refId == null) {
          context.push(RoutePaths.customerRequestQuote);
          break;
        }
        // The detail screen pops with the loaded request when "Sửa" is tapped;
        // the edit form lives on the list screen, so open it there.
        final editQuote = await context.push<QuoteRequest>(RoutePaths.customerRequestQuoteDetailOf(refId));
        if (!mounted || editQuote == null) return;
        context.push(RoutePaths.customerRequestQuote, extra: editQuote);
        break;
      case NotificationRefType.product:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    // Keep the AppBar (and its back button) while loading or on error so the
    // screen is never a dead end.
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thông báo')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thông báo')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                const SizedBox(height: AppSpacing.md),
                Text(_error!, textAlign: TextAlign.center, style: theme.bodyMedium),
                const SizedBox(height: AppSpacing.base),
                AppButton(label: 'Thử lại', onPressed: _load),
              ],
            ),
          ),
        ),
      );
    }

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
