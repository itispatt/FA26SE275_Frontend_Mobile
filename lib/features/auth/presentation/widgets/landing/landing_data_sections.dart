import 'package:flutter/material.dart';
import '../../../../../core/api/landing_service.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_radius.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../shared/widgets/app_button.dart';
import '../../../../../shared/widgets/recipe_card.dart';
import '../../../../../shared/widgets/skeleton.dart';
import '../../../../../shared/widgets/user_avatar.dart';
import '../../../../recipes/domain/entities/comment.dart';
import '../../../../recipes/domain/entities/recipe.dart';
import 'landing_common.dart';

/// Loads [load] once and renders [builder] with the result. While loading
/// it shows [skeleton]; on failure or an empty result the section is left
/// out entirely, so one broken endpoint never breaks the landing page.
class _LandingAsyncSection<T> extends StatefulWidget {
  const _LandingAsyncSection({
    required this.load,
    required this.skeleton,
    required this.builder,
    required this.isEmpty,
  });

  final Future<T> Function() load;
  final Widget skeleton;
  final Widget Function(BuildContext context, T data) builder;
  final bool Function(T data) isEmpty;

  @override
  State<_LandingAsyncSection<T>> createState() => _LandingAsyncSectionState<T>();
}

class _LandingAsyncSectionState<T> extends State<_LandingAsyncSection<T>> {
  late final Future<T> _future = widget.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return widget.skeleton;
        final data = snapshot.data;
        if (snapshot.hasError || data == null || widget.isEmpty(data)) return const SizedBox.shrink();
        return widget.builder(context, data);
      },
    );
  }
}

/// Section wrapper: screen padding + bottom gap between sections.
class _SectionPadding extends StatelessWidget {
  const _SectionPadding({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.screenPadding, 0, AppSpacing.screenPadding, AppSpacing.xxl),
      child: child,
    );
  }
}

// ─── Categories ──────────────────────────────────────────────────────────

class LandingCategoriesSection extends StatelessWidget {
  const LandingCategoriesSection({super.key});

  @override
  Widget build(BuildContext context) {
    return _LandingAsyncSection<List<({String id, String name})>>(
      load: () => LandingService().getCategories(),
      isEmpty: (data) => data.isEmpty,
      skeleton: _SectionPadding(
        child: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final w in const [88.0, 120.0, 72.0, 104.0, 96.0])
              AppSkeleton(width: w, height: 32, borderRadius: AppRadius.full),
          ],
        ),
      ),
      builder: (context, categories) => _SectionPadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LandingSectionHeader(title: 'Bạn muốn làm bánh gì?'),
            // Wrap, not a horizontal scroller: every category stays visible
            // without a sideways swipe.
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final c in categories)
                  ActionChip(
                    label: Text(c.name),
                    avatar: const Icon(Icons.cake_outlined, size: 18, color: AppColors.primary),
                    backgroundColor: AppColors.surfaceContainerLow,
                    side: const BorderSide(color: AppColors.border),
                    shape: const StadiumBorder(),
                    onPressed: () => showLandingLoginPrompt(
                      context,
                      reason: 'Đăng nhập để xem các công thức thuộc danh mục "${c.name}".',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Featured recipes ────────────────────────────────────────────────────

class LandingFeaturedRecipesSection extends StatelessWidget {
  const LandingFeaturedRecipesSection({super.key});

  static const _count = 3;

  @override
  Widget build(BuildContext context) {
    const header = LandingSectionHeader(
      title: 'Công thức được yêu thích',
      subtitle: 'Được cộng đồng chấm điểm cao nhất',
    );
    return _LandingAsyncSection<List<Recipe>>(
      load: () => LandingService().getFeaturedRecipes(size: _count),
      isEmpty: (data) => data.isEmpty,
      skeleton: _SectionPadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            for (var i = 0; i < 2; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              const _RecipeCardSkeleton(),
            ],
          ],
        ),
      ),
      builder: (context, recipes) {
        void prompt(Recipe r) =>
            showLandingLoginPrompt(context, reason: 'Đăng nhập để xem nguyên liệu và các bước làm "${r.title}".');
        return _SectionPadding(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              for (var i = 0; i < recipes.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                RecipeCard(
                  recipe: recipes[i],
                  isBookmarked: false,
                  onTap: () => prompt(recipes[i]),
                  onBookmarkTap: () => showLandingLoginPrompt(context, reason: 'Đăng nhập để lưu công thức này.'),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              LandingCtaButton(
                label: 'Xem tất cả công thức',
                variant: AppButtonVariant.outline,
                onPressed: () =>
                    showLandingLoginPrompt(context, reason: 'Đăng nhập để tìm kiếm và lọc toàn bộ công thức.'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Same footprint as [RecipeCard]: 16:9 cover, then title and meta lines.
class _RecipeCardSkeleton extends StatelessWidget {
  const _RecipeCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 16 / 9, child: AppSkeleton(borderRadius: AppRadius.xl)),
          Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: LinesSkeleton(),
          ),
        ],
      ),
    );
  }
}

// ─── Community comments ──────────────────────────────────────────────────

/// Newest real recipe comments. Hidden when [kLandingShowCommunity] is off.
class LandingCommunitySection extends StatelessWidget {
  const LandingCommunitySection({super.key});

  @override
  Widget build(BuildContext context) {
    if (!kLandingShowCommunity) return const SizedBox.shrink();
    const header = LandingSectionHeader(
      title: 'Cộng đồng nói gì',
      subtitle: 'Bình luận mới nhất trên các công thức',
    );
    return _LandingAsyncSection<List<Comment>>(
      load: () => LandingService().getRecentComments(),
      isEmpty: (data) => data.isEmpty,
      skeleton: const _SectionPadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [header, ListItemCardSkeleton(items: 2)],
        ),
      ),
      builder: (context, comments) => _SectionPadding(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            for (var i = 0; i < comments.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.md),
              _CommentCard(comment: comments[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment});

  final Comment comment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final name = (comment.author?.fullName ?? '').trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.base),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.format_quote_rounded, color: AppColors.secondary, size: 28),
          const SizedBox(height: AppSpacing.xs),
          Text(
            comment.content.trim(),
            style: theme.bodyLarge?.copyWith(height: 1.5),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              UserAvatar(avatarUrl: comment.author?.avatarUrl, radius: 16),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  name.isEmpty ? 'Thành viên' : name,
                  style: theme.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(_timeAgo(comment.createdAt), style: theme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }

  static String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time.toLocal());
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
    if (diff.inDays < 1) return '${diff.inHours} giờ trước';
    if (diff.inDays < 30) return '${diff.inDays} ngày trước';
    final t = time.toLocal();
    return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
  }
}
