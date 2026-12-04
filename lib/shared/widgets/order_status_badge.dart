import 'package:flutter/material.dart';
import '../../features/orders/domain/entities/order.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

class OrderStatusBadge extends StatelessWidget {
  const OrderStatusBadge({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final tone = _tone;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: tone.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 12, color: tone.foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              _label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: tone.foreground),
            ),
          ),
        ],
      ),
    );
  }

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
      case OrderStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  /// Same tones as the web: `ORDER_STATUS_TONE` (`lib/orderStatus.ts`) and
  /// `STATUS_TONE_CLASS` (`lib/statusStyles.ts`).
  ({Color background, Color foreground, Color border}) get _tone {
    ({Color background, Color foreground, Color border}) tinted(Color base, {double fill = 0.1, Color? text}) =>
        (background: base.withValues(alpha: fill), foreground: text ?? base, border: base.withValues(alpha: 0.3));
    return switch (status) {
      OrderStatus.awaitingPayment => (
        background: AppColors.muted,
        foreground: AppColors.mutedForeground,
        border: AppColors.border,
      ),
      OrderStatus.pending => tinted(AppColors.warning),
      OrderStatus.confirmed => tinted(AppColors.primary),
      OrderStatus.readyToShip => tinted(AppColors.secondary, fill: 0.2, text: AppColors.secondaryForeground),
      OrderStatus.shipping => tinted(AppColors.accent, fill: 0.15),
      OrderStatus.delivered => tinted(AppColors.success),
      OrderStatus.cancelled => tinted(AppColors.destructive),
    };
  }
}
