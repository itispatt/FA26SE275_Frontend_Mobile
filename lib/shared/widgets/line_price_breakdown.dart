import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_utils.dart';
import '../../core/utils/quantity_utils.dart';
import '../../features/orders/domain/entities/line_pricing.dart';

/// Small print under an order or wholesale-request line: which discount
/// applied, and how many units at which price.
class LinePriceBreakdown extends StatelessWidget {
  const LinePriceBreakdown({super.key, required this.pricing});

  final LinePricing pricing;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final warning = muted?.copyWith(color: AppColors.warning);
    final original = pricing.originalUnitPrice;
    final applied = pricing.appliedDiscountPercent ?? 0;
    final min = pricing.wholesaleMinBaseQuantity;
    final baseUnit = pricing.baseUnitName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (pricing.usesWholesaleTier)
          Text(
            'Bậc sỉ${min != null && baseUnit != null ? ' từ ${formatVnNumber(min)} $baseUnit' : ''}: '
            'giảm ${formatVnNumber(pricing.wholesaleDiscountPercent!)}%',
            style: muted,
          )
        else if (applied > 0)
          Text('Giảm giá sản phẩm: ${formatVnNumber(applied)}%', style: muted),
        if (pricing.regularQuantity > 0)
          Text.rich(
            TextSpan(
              text: '${pricing.regularQuantity} × ${formatVnd(pricing.unitPrice)}',
              children: [
                if (original != null && original > pricing.unitPrice) ...[
                  const TextSpan(text: '  '),
                  TextSpan(
                    text: formatVnd(original),
                    style: const TextStyle(decoration: TextDecoration.lineThrough),
                  ),
                ],
              ],
            ),
            style: muted,
          ),
        if (pricing.hasExpiryDiscount)
          Text(
            '${pricing.expiryDiscountQuantity} × ${formatVnd(pricing.expiryDiscountUnitPrice!)} · Giảm giá cận hạn',
            style: warning,
          ),
        if (pricing.insufficientStock) Text('Cửa hàng sẽ xác nhận lại số lượng', style: warning),
      ],
    );
  }
}
