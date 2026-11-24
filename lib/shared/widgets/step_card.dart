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
                Row(
                  children: [
                    Expanded(child: Text(step.instruction, style: theme.bodyMedium)),
                    if (step.durationMinutes > 0) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const Icon(Icons.schedule, size: 14, color: AppColors.mutedForeground),
                      const SizedBox(width: 2),
                      Text('${step.durationMinutes} phút', style: theme.bodySmall),
                    ],
                  ],
                ),
                if (step.notes != null && step.notes!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text('Ghi chú: ${step.notes}', style: theme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
                ],
                if (step.ingredients.isNotEmpty || step.tools.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final ingredient in step.ingredients) Chip(label: Text(ingredient.label)),
                      for (final tool in step.tools) Chip(label: Text('🔧 ${tool.label}')),
                    ],
                  ),
                ],
                if (step.imageUrls.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 100,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: step.imageUrls.length,
                      separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                      itemBuilder: (context, index) => ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: Image.network(
                          step.imageUrls[index],
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 100,
                            height: 100,
                            color: AppColors.muted,
                            child: const Icon(Icons.broken_image_outlined, size: 20, color: AppColors.mutedForeground),
                          ),
                        ),
                      ),
                    ),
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
