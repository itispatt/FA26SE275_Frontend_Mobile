import 'package:flutter/material.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'app_badge.dart';
import 'app_card.dart';

class RecipeCard extends StatelessWidget {
  RecipeCard({super.key, required this.recipe, this.onTap, this.onBookmarkTap, bool? isBookmarked})
      : isBookmarked = isBookmarked ?? recipe.isBookmarked;

  final Recipe recipe;
  final VoidCallback? onTap;
  final VoidCallback? onBookmarkTap;
  final bool isBookmarked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: recipe.thumbnailUrl == null
                  ? Container(
                      color: AppColors.muted,
                      child: const Icon(Icons.cake_outlined, size: 32, color: AppColors.mutedForeground),
                    )
                  : Image.network(recipe.thumbnailUrl!, fit: BoxFit.cover),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(recipe.title, style: theme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    GestureDetector(
                      onTap: onBookmarkTap,
                      child: Icon(
                        isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                        size: 20,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(recipe.description, style: theme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    AppBadge(label: recipe.difficulty.name, variant: AppBadgeVariant.outline),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(Icons.schedule, size: 14, color: AppColors.mutedForeground),
                    const SizedBox(width: 2),
                    Text('${recipe.prepTimeMinutes + recipe.bakeTimeMinutes}m', style: theme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
