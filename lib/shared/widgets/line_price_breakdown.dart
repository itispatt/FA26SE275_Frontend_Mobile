import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/quantity_utils.dart';
import '../../features/orders/domain/entities/line_pricing.dart';

/// What an order or wholesale-request line costs: one block per price the
/// units are sold at (quantity × unit price on the left, its amount in the
/// right-hand column), then the line total when there are two blocks.
class LinePriceBreakdown extends StatelessWidget {
  const LinePriceBreakdown({super.key, required this.pricing, required this.unitName});

  final LinePricing pricing;
  final String unitName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final applied = pricing.appliedDiscountPercent ?? 0;
    final min = pricing.wholesaleMinBaseQuantity;
    final baseUnit = pricing.baseUnitName;
    final bold = theme.titleSmall?.copyWith(fontWeight: FontWeight.w700);
    final isSplit = pricing.hasExpiryDiscount && pricing.regularQuantity > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pricing.regularQuantity > 0)
          _PriceBlock(
            label: pricing.usesWholesaleTier
                ? 'Giá sỉ${min != null && baseUnit != null ? ' (từ ${formatVnNumber(min)} $baseUnit)' : ''}'
                : applied > 0
                ? 'Giảm giá sản phẩm'
                : isSplit
                ? 'Giá thường'
                : null,
            percent: applied > 0 ? applied : (pricing.usesWholesaleTier ? pricing.wholesaleDiscountPercent : null),
            quantity: _quantity(pricing.regularQuantity),
            unitPrice: pricing.unitPrice,
            originalUnitPrice: pricing.originalUnitPrice,
            amount: pricing.regularTotal,
            isLineTotal: !isSplit,
          ),
        if (isSplit) const SizedBox(height: AppSpacing.sm),
        if (pricing.hasExpiryDiscount)
          _PriceBlock(
            label: 'Giá ưu đãi',
            percent: pricing.expiryDiscountPercent,
            quantity: _quantity(pricing.expiryDiscountQuantity),
            unitPrice: pricing.expiryDiscountUnitPrice!,
            originalUnitPrice: pricing.originalUnitPrice,
            amount: pricing.expiryDiscountTotal,
            isLineTotal: !isSplit,
          ),
        if (isSplit) ...[
          const SizedBox(height: AppSpacing.sm),
          _AmountRow(
            left: Text('Thành tiền (${_quantity(pricing.quantity)})', style: bold),
            amount: pricing.lineTotal,
            amountStyle: bold,
          ),
        ],
        if (pricing.insufficientStock) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              const Icon(Icons.info_outline, size: 14, color: AppColors.warning),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Cửa hàng sẽ xác nhận lại số lượng',
                  style: theme.bodySmall?.copyWith(color: AppColors.warning),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // The name is empty when the unit was deleted since.
  String _quantity(int quantity) => unitName.isEmpty ? '$quantity' : '$quantity $unitName';
}

class _PriceBlock extends StatelessWidget {
  const _PriceBlock({
    required this.label,
    required this.percent,
    required this.quantity,
    required this.unitPrice,
    required this.originalUnitPrice,
    required this.amount,
    required this.isLineTotal,
  });

  final String? label;
  final double? percent;
  final String quantity;
  final double unitPrice;
  final double? originalUnitPrice;
  final double amount;

  /// The only block of its line, so [amount] is what the whole line costs.
  final bool isLineTotal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final original = originalUnitPrice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label case final label?)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              Text(label, style: muted),
              if (percent case final percent?) _PercentBadge(percent: percent),
            ],
          ),
        _AmountRow(
          left: Text('$quantity × ${formatVnd(unitPrice)}', style: theme.bodyMedium),
          amount: amount,
          amountStyle: isLineTotal ? theme.titleSmall?.copyWith(fontWeight: FontWeight.w700) : theme.bodyMedium,
        ),
        if (original != null && original > unitPrice)
          Text.rich(
            TextSpan(
              text: 'Giá gốc ',
              children: [
                TextSpan(
                  text: formatVnd(original),
                  style: const TextStyle(decoration: TextDecoration.lineThrough),
                ),
              ],
            ),
            style: muted,
          ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.left, required this.amount, required this.amountStyle});

  final Widget left;
  final double amount;
  final TextStyle? amountStyle;

  @override
  Widget build(BuildContext context) {
    final amountText = Text(formatVnd(amount), style: amountStyle, textAlign: TextAlign.end);
    // At large text sizes the amount would leave the left side no room.
    if (MediaQuery.textScalerOf(context).scale(10) > 14) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, amountText]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: AppSpacing.md),
        amountText,
      ],
    );
  }
}

class _PercentBadge extends StatelessWidget {
  const _PercentBadge({required this.percent});

  final double percent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: AppColors.success.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(AppRadius.full),
    ),
    child: Text(
      '-${formatVnNumber(percent)}%',
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
    ),
  );
}
