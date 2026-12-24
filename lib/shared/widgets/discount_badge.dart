import 'package:flutter/material.dart';

import '../../core/utils/quantity_utils.dart';
import 'status_tone_badge.dart';

/// "-15%": the one look for a discount, soft green like the web's. Opaque, so it stays readable on top of
/// a product photo.
class DiscountBadge extends StatelessWidget {
  const DiscountBadge({super.key, required this.percent});

  final num percent;

  @override
  Widget build(BuildContext context) => StatusToneBadge(
    label: '-${formatQuantity(percent, decimals: 1).replaceAll('.', ',')}%',
    tone: StatusTone.success,
    opaque: true,
  );
}
