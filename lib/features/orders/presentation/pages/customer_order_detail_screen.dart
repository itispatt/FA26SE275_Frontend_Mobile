import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/order_status_badge.dart';
import '../../../../core/api/order_service.dart';
import '../../domain/entities/order.dart';

/// `GET /orders/me` only returns an `OrderSummaryResponse` (id/status/total),
/// not the full detail — so this screen is always navigated to with just an
/// [orderId] and fetches the full [Order] itself, rather than receiving one
/// pre-built from the list screen.
class CustomerOrderDetailScreen extends StatefulWidget {
  const CustomerOrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  State<CustomerOrderDetailScreen> createState() => _CustomerOrderDetailScreenState();
}

class _CustomerOrderDetailScreenState extends State<CustomerOrderDetailScreen> {
  static const _timeline = [
    OrderStatus.pending,
    OrderStatus.confirmed,
    OrderStatus.readyToShip,
    OrderStatus.shipping,
    OrderStatus.delivered,
  ];

  final _orderService = OrderService();
  Order? _order;
  bool _isLoading = true;
  bool _isActionInProgress = false;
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
      final order = await _orderService.getById(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = order;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải đơn hàng: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _cancel() async {
    setState(() => _isActionInProgress = true);
    try {
      final updated = await _orderService.cancel(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _isActionInProgress = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hủy đơn hàng không thành công: $e')));
    }
  }

  Future<void> _confirmReceived() async {
    setState(() => _isActionInProgress = true);
    try {
      final updated = await _orderService.confirmReceived(widget.orderId);
      if (!mounted) return;
      setState(() {
        _order = updated;
        _isActionInProgress = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isActionInProgress = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Xác nhận đã nhận hàng không thành công: $e')));
    }
  }

  String get _paymentMethodLabel {
    switch (_order!.paymentMethod) {
      case OrderPaymentMethod.payos:
        return 'Chuyển khoản qua PayOS';
      case OrderPaymentMethod.bankTransfer:
        return 'Chuyển khoản ngân hàng';
      case OrderPaymentMethod.cod:
        return 'Thanh toán khi nhận hàng';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || _order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đơn hàng')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                const SizedBox(height: AppSpacing.md),
                Text(_error ?? 'Không tìm thấy đơn hàng.', textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.md),
                AppButton(label: 'Thử lại', onPressed: _load),
              ],
            ),
          ),
        ),
      );
    }
    final order = _order!;
    final theme = Theme.of(context).textTheme;
    final currentIndex = _timeline.indexOf(order.status);

    return Scaffold(
      appBar: AppBar(title: Text(order.code)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Row(
            children: [
              Text('Trạng thái', style: theme.titleMedium),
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
            )
          else if (order.cancelReason != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Đã hủy: ${order.cancelReason}', style: theme.bodySmall?.copyWith(color: AppColors.destructive)),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Địa chỉ giao hàng', style: theme.titleSmall),
          Text(order.fullAddress, style: theme.bodyMedium),
          const SizedBox(height: AppSpacing.xs),
          Text('${order.receiverName} · ${order.receiverPhone}', style: theme.bodySmall),
          if (order.carrierName != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Text('Đơn vị vận chuyển: ${order.carrierName}${order.shippingService != null ? ' (${order.shippingService})' : ''}', style: theme.bodySmall),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Icon(Icons.payment_outlined, size: 16, color: AppColors.mutedForeground),
              const SizedBox(width: AppSpacing.xs),
              Text('Thanh toán: $_paymentMethodLabel', style: theme.bodySmall),
            ],
          ),
          if (order.note.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                const Icon(Icons.sticky_note_2_outlined, size: 16, color: AppColors.mutedForeground),
                const SizedBox(width: AppSpacing.xs),
                Expanded(child: Text('Ghi chú: ${order.note}', style: theme.bodySmall)),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          Text('Sản phẩm', style: theme.titleSmall),
          for (final item in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(child: Text('${item.productName} (${item.unitName}) x${item.quantity}')),
                  Text('${item.lineTotal.toStringAsFixed(0)}₫'),
                ],
              ),
            ),
          const Divider(),
          Row(
            children: [
              const Text('Tiền hàng'),
              const Spacer(),
              Text('${order.productsPrice.toStringAsFixed(0)}₫'),
            ],
          ),
          Row(
            children: [
              const Text('Phí vận chuyển'),
              const Spacer(),
              Text('${order.shippingFee.toStringAsFixed(0)}₫'),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Text('Tổng cộng', style: theme.titleMedium),
              const Spacer(),
              Text('${order.total.toStringAsFixed(0)}₫', style: theme.titleMedium?.copyWith(color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          if (order.status.isCancellable)
            AppButton(
              label: 'Hủy đơn hàng',
              variant: AppButtonVariant.destructive,
              isLoading: _isActionInProgress,
              onPressed: _isActionInProgress ? null : _cancel,
            ),
          if (order.canConfirmReceived) ...[
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Xác nhận đã nhận hàng',
              isLoading: _isActionInProgress,
              onPressed: _isActionInProgress ? null : _confirmReceived,
            ),
          ],
        ],
      ),
    );
  }
}
