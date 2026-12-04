import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../../shared/widgets/order_status_badge.dart';
import '../../../../core/api/order_service.dart';
import '../../data/models/order_model.dart';
import '../../domain/entities/order.dart';
import '../../../../core/network/api_error_messages.dart';
import '../../../../core/utils/currency_utils.dart';

class CustomerOrderHistoryScreen extends StatelessWidget {
  const CustomerOrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Đơn hàng của tôi'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Tất cả'),
              Tab(text: 'Đang chờ xử lý'),
              Tab(text: 'Đã xác nhận'),
              Tab(text: 'Đang giao hàng'),
              Tab(text: 'Đã giao hàng'),
              Tab(text: 'Đã hủy'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _OrderList(status: null),
            _OrderList(status: OrderStatus.pending),
            _OrderList(status: OrderStatus.confirmed),
            _OrderList(status: OrderStatus.shipping),
            _OrderList(status: OrderStatus.delivered),
            _OrderList(status: OrderStatus.cancelled),
          ],
        ),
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
  final _orderService = OrderService();
  List<OrderSummaryModel> _orders = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _orderService.getSummaries(status: widget.status);
      if (!mounted) return;
      setState(() {
        _orders = response;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải danh sách đơn hàng.');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    if (_isLoading) {
      return Semantics(
        label: 'Đang tải danh sách đơn hàng',
        liveRegion: true,
        child: ListView.separated(
          padding: const EdgeInsets.all(AppSpacing.base),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 6,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, _) => const _OrderCardSkeleton(),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: theme.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(onPressed: _load, child: const Text('Thử lại')),
            ],
          ),
        ),
      );
    }
    if (_orders.isEmpty) {
      return Center(child: Text('Chưa có đơn hàng nào ở đây.', style: theme.bodyMedium));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.base),
      itemCount: _orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final order = _orders[index];
        return AppCard(
          onTap: () => context.push(RoutePaths.customerOrderDetail, extra: order.id),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.code, style: theme.titleMedium),
                    Text('${order.createdAt.day}/${order.createdAt.month}/${order.createdAt.year}', style: theme.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(formatVnd(order.total), style: theme.titleSmall),
                  ],
                ),
              ),
              OrderStatusBadge(status: order.status),
            ],
          ),
        );
      },
    );
  }
}

/// Loading placeholder mirroring one order card: code / date / total on the
/// left, status badge on the right, inside the same [AppCard].
class _OrderCardSkeleton extends StatelessWidget {
  const _OrderCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 120, height: 16, borderRadius: 8), // code
                SizedBox(height: 6),
                AppSkeleton(width: 72, height: 12, borderRadius: 6), // date
                SizedBox(height: AppSpacing.sm),
                AppSkeleton(width: 96, height: 14, borderRadius: 7), // total
              ],
            ),
          ),
          SizedBox(width: AppSpacing.md),
          AppSkeleton(width: 84, height: 24, borderRadius: AppRadius.full), // status badge
        ],
      ),
    );
  }
}
