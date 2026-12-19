import 'package:flutter/material.dart';
import '../../features/orders/domain/entities/order.dart';
import 'status_tone_badge.dart';

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => StatusToneBadge(label: _label, icon: _icon, tone: _tone);

  String get _label {
    switch (status) {
      case OrderStatus.awaitingPayment:
        return 'Chờ thanh toán';
      case OrderStatus.pending:
        return 'Chờ xác nhận';
      case OrderStatus.confirmed:
        return 'Đã xác nhận';
      case OrderStatus.readyToShip:
        return 'Sẵn sàng giao';
      case OrderStatus.shipping:
        return 'Đang giao';
      case OrderStatus.delivered:
        return 'Đã giao';
      case OrderStatus.returned:
        return 'Đã hoàn hàng';
      case OrderStatus.cancelled:
        return 'Đã hủy';
    }
  }

  IconData get _icon {
    switch (status) {
      case OrderStatus.awaitingPayment:
        return Icons.hourglass_empty;
      case OrderStatus.pending:
        return Icons.schedule;
      case OrderStatus.confirmed:
        return Icons.settings_outlined;
      case OrderStatus.readyToShip:
        return Icons.inventory_2_outlined;
      case OrderStatus.shipping:
        return Icons.local_shipping_outlined;
      case OrderStatus.delivered:
        return Icons.check_circle_outline;
      case OrderStatus.returned:
        return Icons.assignment_return_outlined;
      case OrderStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  /// The web's `ORDER_STATUS_TONE` (`lib/orderStatus.ts`).
  StatusTone get _tone => switch (status) {
    OrderStatus.awaitingPayment => StatusTone.neutral,
    OrderStatus.pending => StatusTone.warning,
    OrderStatus.confirmed => StatusTone.info,
    OrderStatus.readyToShip => StatusTone.progress,
    OrderStatus.shipping => StatusTone.active,
    OrderStatus.delivered => StatusTone.success,
    OrderStatus.returned => StatusTone.returned,
    OrderStatus.cancelled => StatusTone.danger,
  };
}
