import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// 1-5 star widget. Read-only when [onChanged] is null (display), interactive
/// otherwise (rating input).
class RatingBar extends StatelessWidget {
  const RatingBar({super.key, required this.value, this.onChanged, this.size = 20});

  final double value;
  final ValueChanged<int>? onChanged;
  final double size;

  /// Material minimum touch target for each star when interactive.
  static const double _minTapTarget = 48;

  @override
  Widget build(BuildContext context) {
    final interactive = onChanged != null;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          if (interactive)
            Semantics(
              button: true,
              selected: value >= i,
              label: 'Chấm $i sao',
              excludeSemantics: true,
              child: InkResponse(
                onTap: () => onChanged!(i),
                radius: _minTapTarget / 2,
                child: SizedBox(
                  width: size < _minTapTarget ? _minTapTarget : size,
                  height: size < _minTapTarget ? _minTapTarget : size,
                  child: Center(child: _star(i)),
                ),
              ),
            )
          else
            Padding(padding: const EdgeInsets.only(right: 2), child: _star(i)),
      ],
    );
    if (interactive) return row;
    // Read-only: one label instead of five unlabeled star icons.
    final shown = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
    return Semantics(label: 'Đánh giá $shown trên 5 sao', excludeSemantics: true, child: row);
  }

  Widget _star(int i) => Icon(
    value >= i ? Icons.star : (value > i - 1 ? Icons.star_half : Icons.star_border),
    size: size,
    color: AppColors.secondary,
  );
}
