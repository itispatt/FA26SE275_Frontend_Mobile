import 'package:flutter/material.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'app_card.dart';

class StepCard extends StatelessWidget {
  const StepCard({super.key, required this.step});

  final RecipeStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primary,
            child: Text('${step.stepNumber}', style: const TextStyle(color: AppColors.primaryForeground, fontSize: 12)),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(step.instruction, style: theme.bodyMedium),
                if (step.imageUrl != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: Image.network(step.imageUrl!, fit: BoxFit.cover),
                  ),
                ],
                if (step.videoUrl != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    height: 160,
                    decoration: BoxDecoration(
                      color: AppColors.muted,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Center(child: Icon(Icons.play_circle_outline, size: 40, color: AppColors.primary)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
