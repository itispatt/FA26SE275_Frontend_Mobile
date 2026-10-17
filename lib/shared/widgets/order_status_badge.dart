import 'package:flutter/material.dart';
import '../../features/orders/domain/entities/order.dart';
import 'app_badge.dart';

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    return AppBadge(label: _label, variant: _variant, icon: _icon);
  }

  String get _label {
    switch (status) {
      case OrderStatus.awaitingPayment:
        return 'Awaiting payment';
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.readyToShip:
        return 'Ready to ship';
      case OrderStatus.shipping:
        return 'Shipping';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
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
      case OrderStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  AppBadgeVariant get _variant {
    switch (status) {
      case OrderStatus.awaitingPayment:
        return AppBadgeVariant.outline;
      case OrderStatus.pending:
        return AppBadgeVariant.outline;
      case OrderStatus.confirmed:
        return AppBadgeVariant.secondary;
      case OrderStatus.readyToShip:
        return AppBadgeVariant.secondary;
      case OrderStatus.shipping:
        return AppBadgeVariant.primary;
      case OrderStatus.delivered:
        return AppBadgeVariant.ghost;
      case OrderStatus.cancelled:
        return AppBadgeVariant.destructive;
    }
  }
}
