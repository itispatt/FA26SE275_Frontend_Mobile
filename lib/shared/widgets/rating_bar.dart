import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// 1-5 star widget. Read-only when [onChanged] is null (display), interactive
/// otherwise (rating input).
class RatingBar extends StatelessWidget {
  const RatingBar({super.key, required this.value, this.onChanged, this.size = 20});

  final double value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(i),
              child: Icon(
                value >= i ? Icons.star : (value > i - 1 ? Icons.star_half : Icons.star_border),
                size: size,
                color: AppColors.secondary,
              ),
            ),
          ),
      ],
    );
  }
}
