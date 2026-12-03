import 'package:flutter/material.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'recipe_video_player.dart';

/// One step of a recipe, drawn as a timeline entry: numbered marker on the
/// left joined to the next step by a vertical line (omitted when [isLast]),
/// content on the right — instruction, duration, the ingredients/tools the
/// step uses, a highlighted note, then its photos and video.
class StepCard extends StatelessWidget {
  const StepCard({super.key, required this.step, this.isLast = false, this.durationMarker, this.ingredientMarker});

  final RecipeStep step;
  final bool isLast;

  /// Shown in place of the duration pill (e.g. a "missing duration" warning).
  final Widget? durationMarker;

  /// Optional marker drawn after an ingredient chip (e.g. a quantity warning).
  final Widget? Function(RecipeStepItem ingredient)? ingredientMarker;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final notes = step.notes?.trim() ?? '';

    // Connector drawn as a Positioned line rather than via IntrinsicHeight —
    // the horizontal image ListView below can't report intrinsic sizes.
    return Stack(
      children: [
        if (!isLast)
          Positioned(
            left: 15,
            top: 32 + AppSpacing.xs,
            bottom: AppSpacing.xs,
            child: Container(width: 2, color: AppColors.primaryContainer),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primary,
              child: Text(
                '${step.stepNumber}',
                style: theme.labelLarge?.copyWith(color: AppColors.primaryForeground, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Bước ${step.stepNumber}', style: theme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        const Spacer(),
                        if (durationMarker != null)
                          durationMarker!
                        else if (step.durationMinutes > 0)
                          _DurationPill(minutes: step.durationMinutes),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(step.instruction, style: theme.bodyMedium?.copyWith(height: 1.45)),
                    if (step.ingredients.isNotEmpty || step.tools.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final ingredient in step.ingredients)
                            _ItemChip(
                              label: ingredient.label,
                              icon: Icons.egg_outlined,
                              pending: !ingredient.inCatalog,
                              trailing: ingredientMarker?.call(ingredient),
                            ),
                          for (final tool in step.tools)
                            _ItemChip(label: tool.label, icon: Icons.handyman_outlined, pending: !tool.inCatalog),
                        ],
                      ),
                    ],
                    if (notes.isNotEmpty) ...[const SizedBox(height: AppSpacing.sm), _NoteCallout(text: notes)],
                    if (step.imageUrls.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      SizedBox(
                        height: 96,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: step.imageUrls.length,
                          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                          itemBuilder: (context, index) => ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: Image.network(
                              step.imageUrls[index],
                              width: 128,
                              height: 96,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                width: 128,
                                height: 96,
                                color: AppColors.muted,
                                child: const Icon(
                                  Icons.broken_image_outlined,
                                  size: 20,
                                  color: AppColors.mutedForeground,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (step.videoUrl != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      // Lazy: the stream only opens when the user taps play.
                      RecipeVideoPlayer(videoUrl: step.videoUrl!, thumbnailUrl: step.imageUrl),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DurationPill extends StatelessWidget {
  const _DurationPill({required this.minutes});

  final int minutes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.schedule, size: 14, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            '$minutes phút',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Same outlined primary-tone chip as the ingredients tab's tool chips; an
/// AI-created, not-yet-approved item ([pending]) is muted with a "Mới · chờ
/// duyệt" suffix, like the ingredients tab's markers.
class _ItemChip extends StatelessWidget {
  const _ItemChip({required this.label, required this.icon, this.pending = false, this.trailing});

  final String label;
  final IconData icon;
  final bool pending;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = pending ? AppColors.mutedForeground : AppColors.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: pending ? AppColors.border : AppColors.primaryContainer),
        color: pending ? null : AppColors.surfaceContainerLow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(pending ? Icons.help_outline : icon, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              pending ? '$label · Mới · chờ duyệt' : label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 4), trailing!],
        ],
      ),
    );
  }
}

/// Tinted tip box so a step's note stands apart from the instruction text.
class _NoteCallout extends StatelessWidget {
  const _NoteCallout({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline, size: 16, color: AppColors.onSecondaryContainer),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.onSecondaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}
