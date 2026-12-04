import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/api/notification_service.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/realtime/notification_center.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../domain/entities/notification.dart';
import '../notification_format.dart';
import '../notification_navigator.dart';

/// Read-state filter, mapped to the `read` query param of `GET /notifications`.
enum _ReadTab {
  all('Tất cả', null),
  unread('Chưa đọc', false),
  read('Đã đọc', true);

  const _ReadTab(this.label, this.readFilter);

  final String label;
  final bool? readFilter;
}

class CustomerNotificationsScreen extends StatefulWidget {
  const CustomerNotificationsScreen({super.key});

  @override
  State<CustomerNotificationsScreen> createState() => _CustomerNotificationsScreenState();
}

class _CustomerNotificationsScreenState extends State<CustomerNotificationsScreen> {
  static const _pageSize = 20;

  final _notificationService = NotificationService();
  final _recipeService = RecipeService();
  final _scrollController = ScrollController();
  List<AppNotification> _notifications = [];
  _ReadTab _tab = _ReadTab.all;

  /// Bumped by every first-page load so a slow response for a tab the user
  /// already left can't overwrite the current one.
  int _loadToken = 0;
  int _nextPage = 0;
  bool _hasNextPage = false;
  bool _isLoading = true;
  bool _isLoadingMore = false;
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
    _scrollController.addListener(_onScroll);
    _center.addListener(_onCenterChanged);
    // Pushed while this screen is open: show it on top right away.
    _liveSubscription = _center.incoming.listen((n) {
      if (!mounted || _tab == _ReadTab.read || _notifications.any((e) => e.id == n.id)) return;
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
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isLoadingMore || !_hasNextPage) return;
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  void _onCenterChanged() {
    if (mounted) setState(() {});
  }

  /// Reloads from the first page. [silent] refreshes in place (no spinner,
  /// errors ignored) — used for pull-to-refresh and to catch up after a
  /// socket reconnect.
  Future<void> _load({bool silent = false}) async {
    final token = ++_loadToken;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final response = await _notificationService.getAll(read: _tab.readFilter, page: 0, size: _pageSize);
      // Keep the badge in step with what this screen shows.
      unawaited(_center.refreshUnreadCount());
      if (!mounted || token != _loadToken) return;
      setState(() {
        _notifications = response.data;
        _nextPage = 1;
        _hasNextPage = response.hasNextPage;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || silent || token != _loadToken) return;
      setState(() {
        _isLoading = false;
        _error = displayErrorMessage(e, fallback: 'Không thể tải thông báo.');
      });
    }
  }

  Future<void> _loadMore() async {
    final token = _loadToken;
    setState(() => _isLoadingMore = true);
    try {
      final response = await _notificationService.getAll(read: _tab.readFilter, page: _nextPage, size: _pageSize);
      if (!mounted || token != _loadToken) return;
      setState(() {
        // A notification arriving while paging shifts older ones down one
        // slot, so the next page can repeat the previous page's last item.
        final seen = _notifications.map((n) => n.id).toSet();
        _notifications = [..._notifications, ...response.data.where((n) => !seen.contains(n.id))];
        _hasNextPage = response.hasNextPage;
        _nextPage += 1;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      // Keep what's on screen; scrolling again retries.
      setState(() => _isLoadingMore = false);
    }
  }

  void _selectTab(_ReadTab tab) {
    if (tab == _tab) return;
    setState(() {
      _tab = tab;
      _notifications = [];
      _hasNextPage = false;
    });
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    _load();
  }

  void _showError(Object e, String fallback) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: fallback))));
  }

  Future<void> _markAllRead() async {
    try {
      await _notificationService.markAllRead();
      _center.markedAllRead();
      if (!mounted) return;
      if (_tab == _ReadTab.all) {
        setState(() {
          _notifications = _notifications.map((n) => n.copyWith(isRead: true)).toList();
        });
      } else {
        // On a filtered tab the set of rows changes: reload it.
        unawaited(_load(silent: true));
      }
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
      await openNotificationTarget(GoRouter.of(context), notification, recipeService: _recipeService);
    } catch (e) {
      if (!mounted) return;
      _showError(e, 'Không thể mở nội dung thông báo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          IconButton(
            tooltip: 'Đánh dấu tất cả đã đọc',
            onPressed: _unreadCount == 0 ? null : _markAllRead,
            icon: const Icon(Icons.done_all),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: _TabChips(selected: _tab, unreadCount: _unreadCount, onSelected: _selectTab),
        ),
      ),
      // The AppBar (back button + tabs) stays while loading or on error so
      // the screen is never a dead end.
      body: _isLoading
          ? const _NotificationsSkeleton()
          : _error != null
          ? StateMessage.error(message: _error!, onRetry: _load)
          : RefreshIndicator(onRefresh: () => _load(silent: true), child: _buildList()),
    );
  }

  Widget _buildList() {
    if (_notifications.isEmpty) {
      final (icon, message) = switch (_tab) {
        _ReadTab.all => (
          Icons.notifications_none,
          'Chưa có thông báo nào.\nKhi có cập nhật về đơn hàng hay công thức, thông báo sẽ xuất hiện ở đây.',
        ),
        _ReadTab.unread => (Icons.mark_email_read_outlined, 'Bạn đã đọc hết thông báo.'),
        _ReadTab.read => (Icons.notifications_off_outlined, 'Chưa có thông báo đã đọc.'),
      };
      // Scrollable so pull-to-refresh also works on the empty state.
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: SizedBox(
            height: constraints.maxHeight,
            child: StateMessage(icon: icon, message: message),
          ),
        ),
      );
    }

    // Day headers interleaved with rows; the list is already newest-first.
    final entries = <Object>[];
    String? lastDay;
    for (final notification in _notifications) {
      final day = notificationDayLabel(notification.createdAt);
      if (day != lastDay) {
        entries.add(day);
        lastDay = day;
      }
      entries.add(notification);
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: entries.length + (_isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final entry = entries[index];
        if (entry is String) return _DayHeader(label: entry);
        final notification = entry as AppNotification;
        return _NotificationTile(notification: notification, onTap: () => _handleTap(notification));
      },
    );
  }
}

class _TabChips extends StatelessWidget {
  const _TabChips({required this.selected, required this.unreadCount, required this.onSelected});

  final _ReadTab selected;
  final int unreadCount;
  final ValueChanged<_ReadTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.xs),
      child: Row(
        children: [
          for (final tab in _ReadTab.values) ...[
            AppChip.choice(
              label: tab == _ReadTab.unread && unreadCount > 0
                  ? '${tab.label} (${unreadCount > 99 ? '99+' : unreadCount})'
                  : tab.label,
              selected: tab == selected,
              onSelected: (_) => onSelected(tab),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.sm),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.mutedForeground,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

/// One notification. Every text line is single-line (ellipsized) so all rows
/// share one height; a long-press shows the full content. Unread rows get the
/// same cues as the web: a left accent bar, tinted background, primary icon
/// and bold title.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  static IconData _iconFor(NotificationRefType type) {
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final unread = !notification.isRead;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);

    return Semantics(
      label: unread ? 'Chưa đọc' : null,
      child: Tooltip(
        message: notification.content,
        triggerMode: TooltipTriggerMode.longPress,
        child: Material(
          color: unread ? AppColors.primary.withValues(alpha: 0.05) : Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: unread ? AppColors.primary : Colors.transparent, width: 4),
                  bottom: const BorderSide(color: AppColors.border),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: unread ? AppColors.primary.withValues(alpha: 0.12) : AppColors.muted,
                    child: Icon(
                      _iconFor(notification.refType),
                      size: 20,
                      color: unread ? AppColors.primary : AppColors.mutedForeground,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                notification.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.bodyMedium?.copyWith(
                                  fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            _TypeChip(label: notificationTypeLabel(notification.refType)),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          notification.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(notificationRelativeTime(notification.createdAt), maxLines: 1, style: muted),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 24,
                    child: notificationHasTarget(notification)
                        ? const Icon(Icons.chevron_right, size: 20, color: AppColors.mutedForeground)
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.mutedForeground, fontSize: 11),
      ),
    );
  }
}

/// First-load placeholder: a day header strip, then rows shaped like
/// [_NotificationTile] (round icon, title, one line of content, time).
class _NotificationsSkeleton extends StatelessWidget {
  const _NotificationsSkeleton();

  static const _titleWidths = [180.0, 140.0, 200.0, 160.0, 120.0];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đang tải thông báo',
      liveRegion: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          Container(
            color: AppColors.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.sm),
            alignment: AlignmentDirectional.centerStart,
            child: const AppSkeleton(width: 64, height: 12, borderRadius: 6),
          ),
          for (final width in _titleWidths)
            Padding(
              // 4dp unread-bar slot + the tile's own padding.
              padding: const EdgeInsets.fromLTRB(4 + AppSpacing.md, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
              child: Row(
                children: [
                  const AppSkeleton.circle(size: 40),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppSkeleton(width: width, height: 14, borderRadius: 7),
                        const SizedBox(height: 6),
                        const LinesSkeleton(lines: 1),
                        const SizedBox(height: 6),
                        const AppSkeleton(width: 64, height: 10, borderRadius: 5),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
