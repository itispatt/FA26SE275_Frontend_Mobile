import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/order_status_badge.dart';
import '../../data/datasources/order_service.dart';
import '../../domain/entities/order.dart';

class CustomerOrderDetailScreen extends StatefulWidget {
  const CustomerOrderDetailScreen({super.key, required this.order});

  final Order order;

  @override
  State<CustomerOrderDetailScreen> createState() => _CustomerOrderDetailScreenState();
}

class _CustomerOrderDetailScreenState extends State<CustomerOrderDetailScreen> {
  static const _timeline = [OrderStatus.pending, OrderStatus.processing, OrderStatus.shipping, OrderStatus.completed];

  final _orderService = OrderService();
  late Order _order = widget.order;

  Future<void> _cancel() async {
    final updated = await _orderService.cancel(_order.id);
    if (!mounted) return;
    setState(() => _order = updated);
  }

  Future<void> _confirmReceived() async {
    final updated = await _orderService.confirmReceived(_order.id);
    if (!mounted) return;
    setState(() => _order = updated);
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    final theme = Theme.of(context).textTheme;
    final currentIndex = _timeline.indexOf(order.status);

    return Scaffold(
      appBar: AppBar(title: Text(order.id)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Row(
            children: [
              Text('Status', style: theme.titleMedium),
              const Spacer(),
              OrderStatusBadge(status: order.status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (order.status != OrderStatus.cancelled)
            Row(
              children: [
                for (var i = 0; i < _timeline.length; i++) ...[
                  Icon(
                    i <= currentIndex ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 18,
                    color: i <= currentIndex ? AppColors.primary : AppColors.mutedForeground,
                  ),
                  if (i != _timeline.length - 1)
                    Expanded(child: Container(height: 2, color: i < currentIndex ? AppColors.primary : AppColors.border)),
                ],
              ],
            ),
          const SizedBox(height: AppSpacing.lg),
          Text('Shipping address', style: theme.titleSmall),
          Text(order.shippingAddress, style: theme.bodyMedium),
          if (order.shipment != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Text('Carrier: ${order.shipment!.provider}', style: theme.bodySmall),
              ],
            ),
            if (order.shipment!.trackingCode != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  const Icon(Icons.qr_code, size: 16, color: AppColors.mutedForeground),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text('Tracking: ${order.shipment!.trackingCode}', style: theme.bodySmall)),
                ],
              ),
            ],
          ],
          if (order.payment != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.payment_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Text('Payment: ${order.payment!.method} (${order.payment!.status})', style: theme.bodySmall),
              ],
            ),
          ],
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.sticky_note_2_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text('Note: ${order.note}', style: theme.bodySmall)),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Items', style: theme.titleSmall),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(child: Text('${item.product.name} x${item.quantity}')),
                  Text('${item.subtotal.toStringAsFixed(0)}₫'),
                ],
              ),
            ),
          const Divider(),
          Row(
            children: [
              Text('Total', style: theme.titleMedium),
              const Spacer(),
              Text('${order.total.toStringAsFixed(0)}₫', style: theme.titleMedium?.copyWith(color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (order.status.isCancellable)
            AppButton(label: 'Cancel order', variant: AppButtonVariant.destructive, onPressed: _cancel),
          if (order.status.canConfirmReceived) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(label: 'Confirm received', onPressed: _confirmReceived),
          ],
        ],
      ),
    );
  }
}
