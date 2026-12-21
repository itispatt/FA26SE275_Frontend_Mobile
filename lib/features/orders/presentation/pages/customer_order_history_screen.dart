import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/order_status_badge.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../shared/widgets/status_tone_badge.dart';
import '../../../../core/api/order_service.dart';
import '../../data/models/order_model.dart';
import '../../domain/entities/order.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/utils/currency_utils.dart';

class CustomerOrderHistoryScreen extends StatelessWidget {
  const CustomerOrderHistoryScreen({super.key});

  static const _tabs = <(OrderStatus?, String)>[
    (null, 'Tất cả'),
    (OrderStatus.awaitingPayment, 'Chờ thanh toán'),
    (OrderStatus.pending, 'Chờ xác nhận'),
    (OrderStatus.confirmed, 'Đã xác nhận'),
    (OrderStatus.readyToShip, 'Sẵn sàng giao'),
    (OrderStatus.shipping, 'Đang giao'),
    (OrderStatus.delivered, 'Đã giao'),
    (OrderStatus.returned, 'Đã hoàn hàng'),
    (OrderStatus.cancelled, 'Đã hủy'),
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Đơn hàng của tôi'),
          bottom: TabBar(
            isScrollable: true,
            // Material 3 otherwise indents a scrollable tab bar by 52px.
            tabAlignment: TabAlignment.start,
            tabs: [for (final (_, label) in _tabs) Tab(text: label)],
          ),
        ),
        body: TabBarView(children: [for (final (status, _) in _tabs) _OrderList(status: status)]),
      ),
    );
  }
}

class _OrderList extends StatefulWidget {
  const _OrderList({required this.status});

  final OrderStatus? status;

  @override
  State<_OrderList> createState() => _OrderListState();
}

class _OrderListState extends State<_OrderList> {
  static const _pageSize = 20;

  final _orderService = OrderService();
  List<OrderSummaryModel> _orders = [];
  int _loadedPages = 1;
  bool _hasMore = false;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _loadMoreFailed = false;
  String? _error;

  /// Bumped by every reload so a slower "load more" can't append stale rows.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Reloads everything shown so far in one request. [silent] keeps the list
  /// (and its scroll position) on screen meanwhile.
  Future<void> _load({bool silent = false}) async {
    final generation = ++_generation;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final result = await _orderService.getSummaries(status: widget.status, size: _loadedPages * _pageSize);
      if (!mounted || generation != _generation) return;
      setState(() {
        _orders = result.orders;
        // `hasMore` was counted in pages of the larger size, which is still right.
        _hasMore = result.hasMore;
        _isLoading = false;
        _isLoadingMore = false;
        _loadMoreFailed = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      final message = displayErrorMessage(e, fallback: 'Không thể tải danh sách đơn hàng.');
      if (silent && _orders.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        return;
      }
      setState(() {
        _error = message;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    final generation = _generation;
    setState(() {
      _isLoadingMore = true;
      _loadMoreFailed = false;
    });
    try {
      final result = await _orderService.getSummaries(status: widget.status, page: _loadedPages, size: _pageSize);
      if (!mounted || generation != _generation) return;
      final known = {for (final o in _orders) o.id};
      setState(() {
        _orders = [..._orders, for (final o in result.orders) if (!known.contains(o.id)) o];
        _loadedPages++;
        _hasMore = result.hasMore;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _isLoadingMore = false;
        _loadMoreFailed = true;
      });
    }
  }

  /// The order may have been paid or cancelled on the detail screen.
  Future<void> _open(OrderSummaryModel order) async {
    await context.push(RoutePaths.customerOrderDetail, extra: order.id);
    if (mounted) _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Semantics(
        label: 'Đang tải danh sách đơn hàng',
        liveRegion: true,
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.base),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, _) => const _OrderCardSkeleton(),
        ),
      );
    }
    if (_error != null) return StateMessage.error(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: _orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 96),
                StateMessage(icon: Icons.receipt_long_outlined, message: 'Chưa có đơn hàng nào ở đây.'),
              ],
            )
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 400 && !_loadMoreFailed) _loadMore();
                return false;
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.base,
                  AppSpacing.base,
                  AppSpacing.base,
                  AppSpacing.base + MediaQuery.paddingOf(context).bottom,
                ),
                // A footer row while there is more to fetch.
                itemCount: _orders.length + (_hasMore ? 1 : 0),
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  if (index < _orders.length) {
                    return _OrderCard(order: _orders[index], onTap: () => _open(_orders[index]));
                  }
                  // Also the way forward when the first page doesn't fill the
                  // screen, so nothing ever scrolls.
                  return Center(
                    child: _isLoadingMore
                        ? const CircularProgressIndicator()
                        : TextButton(onPressed: _loadMore, child: Text(_loadMoreFailed ? 'Thử lại' : 'Xem thêm')),
                  );
                },
              ),
            ),
    );
  }
}

/// Code and status, then who receives it and how it is paid, then the total.
class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final OrderSummaryModel order;
  final VoidCallback onTap;

  static String _dateTime(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.hour)}:${two(d.minute)} · ${two(d.day)}/${two(d.month)}/${d.year}';
  }

  static String _payment(OrderPaymentMethod method) => switch (method) {
    OrderPaymentMethod.cod => 'Thanh toán khi nhận hàng',
    OrderPaymentMethod.payos => 'Chuyển khoản',
    OrderPaymentMethod.bankTransfer => 'Chuyển khoản ngân hàng',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);

    Widget line(IconData icon, String text) => Row(
      children: [
        Icon(icon, size: 16, color: AppColors.mutedForeground),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: theme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.code, style: theme.titleMedium),
                    const SizedBox(height: 2),
                    Text(_dateTime(order.createdAt), style: muted),
                    if (order.isReplacement) ...[
                      const SizedBox(height: AppSpacing.xs),
                      const StatusToneBadge(
                        label: 'Đơn giao bù',
                        icon: Icons.redeem_outlined,
                        tone: StatusTone.neutral,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const Divider(height: AppSpacing.xl, color: AppColors.border),
          if (order.receiverName.isNotEmpty) ...[
            line(Icons.person_outline, order.receiverName),
            const SizedBox(height: AppSpacing.sm),
          ],
          line(
            // Cash on delivery vs money sent to a bank.
            order.paymentMethod == OrderPaymentMethod.cod ? Icons.payments_outlined : Icons.account_balance_outlined,
            order.isReplacement ? 'Không phải trả tiền' : _payment(order.paymentMethod),
          ),
          const Divider(height: AppSpacing.xl, color: AppColors.border),
          Row(
            children: [
              Text('Tổng tiền', style: muted),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  formatVnd(order.total),
                  textAlign: TextAlign.right,
                  style: theme.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              const Icon(Icons.chevron_right, color: AppColors.mutedForeground),
            ],
          ),
        ],
      ),
    );
  }
}

/// Loading placeholder mirroring [_OrderCard].
class _OrderCardSkeleton extends StatelessWidget {
  const _OrderCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSkeleton(width: 120, height: 16, borderRadius: 8), // code
                    SizedBox(height: 6),
                    AppSkeleton(width: 104, height: 12, borderRadius: 6), // date
                  ],
                ),
              ),
              AppSkeleton(width: 96, height: 22, borderRadius: AppRadius.full), // status
            ],
          ),
          Divider(height: AppSpacing.xl, color: AppColors.border),
          AppSkeleton(width: 140, height: 12, borderRadius: 6),
          SizedBox(height: AppSpacing.sm),
          AppSkeleton(width: 176, height: 12, borderRadius: 6),
          Divider(height: AppSpacing.xl, color: AppColors.border),
          Row(
            children: [
              AppSkeleton(width: 64, height: 12, borderRadius: 6),
              Spacer(),
              AppSkeleton(width: 96, height: 18, borderRadius: 9), // total
            ],
          ),
        ],
      ),
    );
  }
}
