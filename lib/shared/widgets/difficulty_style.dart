import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../features/recipes/domain/entities/recipe.dart';

/// One look for a recipe's difficulty everywhere it's shown (recipe card,
/// recipe detail stats): [DifficultyBars] filled up to the level, colored
/// easy → success, medium → warning, hard → destructive.
extension RecipeDifficultyStyle on RecipeDifficulty {
  /// 1, 2 or 3 filled bars.
  int get level => switch (this) {
    RecipeDifficulty.easy => 1,
    RecipeDifficulty.medium => 2,
    RecipeDifficulty.hard => 3,
  };

  Color get color => switch (this) {
    RecipeDifficulty.easy => AppColors.success,
    RecipeDifficulty.medium => AppColors.warning,
    RecipeDifficulty.hard => AppColors.destructive,
  };
}

/// Three rising bars, the first [RecipeDifficultyStyle.level] of them filled
/// in the level's color and the rest a light neutral — so "Dễ" still reads
/// as 1 of 3 (a single Material signal bar shrinks to a dot at icon sizes).
/// Decorative: the difficulty label next to it carries the meaning.
class DifficultyBars extends StatelessWidget {
  const DifficultyBars({super.key, required this.difficulty, this.size = 16});

  final RecipeDifficulty difficulty;

  /// Height of the tallest bar; the box is [size] × [size].
  final double size;

  @override
  Widget build(BuildContext context) {
    final barWidth = size * 0.22;
    final gap = size * 0.12;
    const heights = [0.45, 0.72, 1.0];
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Container(
                width: barWidth,
                height: size * heights[i],
                decoration: BoxDecoration(
                  color: i < difficulty.level ? difficulty.color : AppColors.border,
                  borderRadius: BorderRadius.circular(barWidth / 2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
