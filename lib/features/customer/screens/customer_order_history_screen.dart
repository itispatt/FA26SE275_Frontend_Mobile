import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/order.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/order_status_badge.dart';

class CustomerOrderHistoryScreen extends StatelessWidget {
  const CustomerOrderHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My orders'),
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'All'),
              Tab(text: 'Pending'),
              Tab(text: 'Processing'),
              Tab(text: 'Shipping'),
              Tab(text: 'Completed'),
              Tab(text: 'Cancelled'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _OrderList(status: null),
            _OrderList(status: OrderStatus.pending),
            _OrderList(status: OrderStatus.processing),
            _OrderList(status: OrderStatus.shipping),
            _OrderList(status: OrderStatus.completed),
            _OrderList(status: OrderStatus.cancelled),
          ],
        ),
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  const _OrderList({required this.status});

  final OrderStatus? status;

  @override
  Widget build(BuildContext context) {
    final orders = mockOrders.where((o) => status == null || o.status == status).toList();
    final theme = Theme.of(context).textTheme;

    if (orders.isEmpty) {
      return Center(child: Text('No orders here.', style: theme.bodyMedium));
    }

    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.base),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final order = orders[index];
        return AppCard(
          onTap: () => context.push(RoutePaths.customerOrderDetail, extra: order),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.id, style: theme.titleMedium),
                    Text('${order.createdAt.day}/${order.createdAt.month}/${order.createdAt.year}', style: theme.bodySmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text('${order.total.toStringAsFixed(0)}₫', style: theme.titleSmall),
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
