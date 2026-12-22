import 'package:flutter/material.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import 'app_card.dart';
import 'difficulty_style.dart';
import 'skeleton.dart';
import 'rating_bar.dart';
import 'status_tone_badge.dart';
import 'user_avatar.dart';
import 'video_frame_thumbnail.dart';

class RecipeCard extends StatelessWidget {
  RecipeCard({super.key, required this.recipe, this.onTap, this.onBookmarkTap, this.footer, bool? isBookmarked})
      : isBookmarked = isBookmarked ?? recipe.isBookmarked;

  final Recipe recipe;
  final VoidCallback? onTap;
  final VoidCallback? onBookmarkTap;
  final bool isBookmarked;

  /// Screen-specific extra (e.g. ingredient match on the AI suggestions
  /// screen), drawn inside the card under a divider so it clearly belongs to
  /// this recipe. Null → the card is unchanged.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: recipe.thumbnailUrl == null
                      ? (recipe.videoUrl != null
                            // No image (typical for AI video recipes): use a frame of the video.
                            ? VideoFrameThumbnail(videoUrl: recipe.videoUrl!, placeholder: const _CoverPlaceholder())
                            : const _CoverPlaceholder())
                      : Image.network(
                          recipe.thumbnailUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            color: AppColors.muted,
                            child: const Icon(Icons.broken_image_outlined, size: 32, color: AppColors.mutedForeground),
                          ),
                        ),
                ),
              ),
              if (recipe.videoUrl != null)
                const Positioned(
                  right: AppSpacing.xs,
                  top: AppSpacing.xs,
                  child: Icon(Icons.play_circle_fill, color: Colors.white, size: 28),
                ),
              if (recipe.imageUrls.length > 1)
                Positioned(
                  left: AppSpacing.xs,
                  bottom: AppSpacing.xs,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.photo_library, color: Colors.white, size: 12),
                        const SizedBox(width: 2),
                        Text('${recipe.imageUrls.length}', style: TextStyle(color: Colors.white, fontSize: AppTypography.xs)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Category = what kind of bake this is: a small
                            // overline label, not a chip — so it doesn't read
                            // like the difficulty (a property, in the stats).
                            if (recipe.category.isNotEmpty) ...[
                              _CategoryLabel(category: recipe.category),
                              const SizedBox(height: 2),
                            ],
                            Text(recipe.title, style: theme.titleMedium, maxLines: 3, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ),
                    // The BE refuses to bookmark a PERSONAL recipe, even the owner's own.
                    if (onBookmarkTap != null && !recipe.isPersonal)
                      IconButton(
                        onPressed: onBookmarkTap,
                        icon: Icon(isBookmarked ? Icons.bookmark : Icons.bookmark_border, color: AppColors.primary),
                        iconSize: 20,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        tooltip: isBookmarked ? 'Bỏ lưu' : 'Lưu',
                      ),
                  ],
                ),
                // Only what is certain: no badge never means "safe" (guests
                // always get false, and staff tagging may be incomplete) nor
                // "not vegetarian".
                if (recipe.hasMyAllergens || recipe.vegetarianStatus == VegetarianStatus.vegetarian) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (recipe.hasMyAllergens)
                        const StatusToneBadge(
                          label: 'Có chất bạn dị ứng',
                          icon: Icons.warning_amber_rounded,
                          tone: StatusTone.danger,
                        ),
                      if (recipe.vegetarianStatus == VegetarianStatus.vegetarian)
                        const StatusToneBadge(label: 'Món chay', icon: Icons.eco_outlined, tone: StatusTone.success),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.xs),
                Text(recipe.description, style: theme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    _InfoStat(
                      icon: DifficultyBars(difficulty: recipe.difficulty),
                      label: recipe.difficulty.label,
                      caption: 'Độ khó',
                    ),
                    _InfoDivider(),
                    // Same wording as the recipe page: a video extraction may
                    // leave a time unknown, shown as "Chưa rõ", never 0.
                    _InfoStat(
                      icon: const _StatIcon(Icons.schedule),
                      label: recipe.hasPrepTime ? '${recipe.prepTimeMinutes} phút' : 'Chưa rõ',
                      caption: 'Chuẩn bị',
                    ),
                    _InfoDivider(),
                    _InfoStat(
                      icon: const _StatIcon(Icons.local_fire_department_outlined),
                      label: recipe.hasBakeTime ? '${recipe.bakeTimeMinutes} phút' : 'Chưa rõ',
                      caption: 'Nấu',
                    ),
                    _InfoDivider(),
                    _InfoStat(icon: const _StatIcon(Icons.people_outline), label: '${recipe.servings}', caption: 'Phần ăn'),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    if (recipe.rating.count > 0) ...[
                      RatingBar(value: recipe.rating.average, size: 14),
                      const SizedBox(width: 4),
                      Text('${recipe.rating.average.toStringAsFixed(1)} (${recipe.rating.count})', style: theme.bodySmall),
                    ] else
                      Text('Chưa có đánh giá', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                  ],
                ),
                if (recipe.bakerStaffName.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      UserAvatar(avatarUrl: recipe.bakerStaffAvatarUrl, radius: 10),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          recipe.bakerStaffName,
                          style: theme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (footer != null) ...[
            const Divider(height: 1),
            Padding(padding: const EdgeInsets.all(AppSpacing.md), child: footer),
          ],
        ],
      ),
    );
  }
}

/// Primary-tone 16dp icon for a card stat.
class _StatIcon extends StatelessWidget {
  const _StatIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Icon(icon, size: 16, color: AppColors.primary);
}

/// One labeled stat (prep/bake time, servings) in the card's info strip —
/// icon + value on top, small caption underneath, so the three stats read as
/// distinct facts instead of a run-on line of text.
class _InfoStat extends StatelessWidget {
  const _InfoStat({required this.icon, required this.label, required this.caption});

  /// 16dp: a [_StatIcon] or [DifficultyBars].
  final Widget icon;
  final String label;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, style: theme.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground, fontSize: AppTypography.xs),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Recipe category as a small primary-tone overline with a tag icon.
class _CategoryLabel extends StatelessWidget {
  const _CategoryLabel({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.local_offer_outlined, size: 12, color: AppColors.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            category,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.muted,
      child: const Icon(Icons.cake_outlined, size: 32, color: AppColors.mutedForeground),
    );
  }
}

class _InfoDivider extends StatelessWidget {
  const _InfoDivider();

  @override
  Widget build(BuildContext context) {
    return Container(height: 28, width: 1, color: AppColors.muted);
  }
}

/// Loading placeholder for one [RecipeCard]: 16:9 cover, title + bookmark,
/// 2-line description, the 4-stat strip (difficulty, prep, bake, servings),
/// rating and
/// author — same card, padding and spacing as the real one.
class RecipeCardSkeleton extends StatelessWidget {
  const RecipeCardSkeleton({super.key});

  static Widget _stat() {
    return const Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSkeleton.circle(size: 16),
          SizedBox(height: 4),
          AppSkeleton(width: 44, height: 12, borderRadius: 6),
          SizedBox(height: 4),
          AppSkeleton(width: 36, height: 10, borderRadius: 5),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            child: const AspectRatio(aspectRatio: 16 / 9, child: AppSkeleton(borderRadius: 0)),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category overline, then title + bookmark button (48dp row
                // like the real IconButton).
                const AppSkeleton(width: 64, height: 10, borderRadius: 5),
                const SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      Expanded(child: LinesSkeleton(lines: 1, lineHeight: 16)),
                      SizedBox(width: AppSpacing.base),
                      AppSkeleton(width: 20, height: 20, borderRadius: 4),
                      SizedBox(width: 14),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                const LinesSkeleton(lines: 2),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    _stat(),
                    const _InfoDivider(),
                    _stat(),
                    const _InfoDivider(),
                    _stat(),
                    const _InfoDivider(),
                    _stat(),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                const AppSkeleton(width: 110, height: 12, borderRadius: 6), // rating
                const SizedBox(height: AppSpacing.xs),
                const Row(
                  children: [
                    AppSkeleton.circle(size: 20),
                    SizedBox(width: AppSpacing.xs),
                    AppSkeleton(width: 96, height: 12, borderRadius: 6),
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
