import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/notification_bell_button.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/product_service.dart';
import '../../../products/domain/entities/product.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../recipes/data/models/recipe_recommendation_response.dart';
import '../../../recipes/domain/entities/recipe.dart';
import '../../../../core/network/api_error_messages.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final _recipeService = RecipeService();
  final _productService = ProductService();
  List<Product> _products = [];
  List<RecipeRecommendationItem> _recommendations = [];
  bool _isLoading = true;
  String? _error;

  bool _initialLoadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Kicked off here rather than `initState` so it's safe to reintroduce an
    // inherited-widget read (e.g. `AuthScope.of(context)` for
    // `isAuthenticated`, needed again once the recommendations call below is
    // re-enabled) without hitting "called before initState() completed".
    if (!_initialLoadStarted) {
      _initialLoadStarted = true;
      _load();
    }
  }

  /// [refresh] is pull-to-refresh: the current content stays on screen
  /// (no skeleton swap under the indicator) and a failure keeps it, showing a
  /// SnackBar instead of replacing the page with the error state.
  Future<void> _load({bool refresh = false}) async {
    if (!refresh) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      // The home screen no longer calls `/api/v1/recipes/search` (backend N+1
      // lazy-load made it too slow). `/recommendations/recipes` is CUSTOMER
      // only (BE 401s guests), hence the `isAuthenticated` gate.
      final isCustomer = AuthScope.of(context).isAuthenticated;
      final products = await _productService.getAll();
      final recommendations = isCustomer ? await _recipeService.getRecommendations() : null;
      if (!mounted) return;
      setState(() {
        _products = products.data;
        _recommendations = recommendations?.recipes ?? [];
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (refresh && _error == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể làm mới trang chủ.'))));
        return;
      }
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải trang chủ.');
        _isLoading = false;
      });
    }
  }

  Future<void> _refresh() => _load(refresh: true);

  Future<void> _toggleRecommendedBookmark(Recipe recipe) async {
    try {
      final isBookmarked = await _recipeService.toggleBookmark(recipe.id, recommId: recipe.recommId);
      if (!mounted) return;
      setState(() {
        _recommendations = [
          for (final item in _recommendations)
            if (item.recipe.id == recipe.id)
              RecipeRecommendationItem(
                recipe: item.recipe.copyWith(isBookmarked: isBookmarked),
                score: item.score,
                reasons: item.reasons,
              )
            else
              item,
        ];
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e))));
    }
  }

  /// Re-checks bookmark flags on the already-loaded [_recipes] against the
  /// server — see [RecipeService.refreshBookmarkedIds].
  Future<void> _syncBookmarkFlags() async {
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      setState(() {
        _recommendations = [
          for (final item in _recommendations)
            RecipeRecommendationItem(
              recipe: item.recipe.copyWith(isBookmarked: ids.contains(item.recipe.id)),
              score: item.score,
              reasons: item.reasons,
            ),
        ];
      });
    } catch (_) {
      // Not worth interrupting the home screen over a resync hiccup.
    }
  }

  /// Static entry card to the AI ingredient picker — needs no data, so it is
  /// shown as-is during the first load too.
  Widget _buildAiCard(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      onTap: () => context.push(RoutePaths.customerAiIngredients),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome, color: AppColors.primary, size: 28),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mình có thể làm món gì với nguyên liệu này?', style: theme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text('Cho chúng tôi biết nguyên liệu của bạn để AI gợi ý công thức.', style: theme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Trang chủ'), actions: const [NotificationBellButton()]),
        body: Semantics(
          label: 'Đang tải trang chủ',
          liveRegion: true,
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.base),
            children: [
              _buildAiCard(context),
              const SizedBox(height: AppSpacing.lg),
              const _HomeSectionTitleSkeleton(width: 168),
              const SizedBox(height: AppSpacing.sm),
              const _ProductBannerSkeleton(),
              // Recommendations are CUSTOMER-only (see `_load`), so guests
              // get no recipe placeholders that would then vanish.
              if (AuthScope.of(context).isAuthenticated) ...[
                const SizedBox(height: AppSpacing.lg),
                const _HomeSectionTitleSkeleton(width: 190),
                const SizedBox(height: AppSpacing.xs),
                const AppSkeleton(width: 260, height: 12, borderRadius: 6),
                const SizedBox(height: AppSpacing.md),
                const RecipeCardSkeleton(),
                const SizedBox(height: AppSpacing.md),
                const RecipeCardSkeleton(),
              ],
            ],
          ),
        ),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Trang chủ'), actions: const [NotificationBellButton()]),
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_outline, size: 40, color: AppColors.destructive),
                        const SizedBox(height: AppSpacing.md),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: AppSpacing.md),
                        AppButton(label: 'Thử lại', onPressed: _load),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Trang chủ'), actions: const [NotificationBellButton()]),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            _buildAiCard(context),
            // Section headings share one style (titleLarge) so both sections
            // read at the same level; the AI card title above is a card title.
            // No products → no heading over an empty box.
            if (_products.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Sản phẩm nổi bật', style: theme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 96,
                child: PageView.builder(
                  itemCount: _products.length > 3 ? 3 : _products.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: _ProductBanner(product: _products[index]),
                  ),
                ),
              ),
            ],
            if (_recommendations.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Gợi ý riêng cho bạn', style: theme.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text('Dựa trên món bạn đã xem, trình độ và sở thích của bạn', style: theme.bodySmall),
              const SizedBox(height: AppSpacing.md),
              for (final item in _recommendations) ...[
                RecipeCard(
                  recipe: item.recipe,
                  onTap: () async {
                    await context.push(RoutePaths.customerRecipeDetail, extra: item.recipe);
                    _syncBookmarkFlags();
                  },
                  onBookmarkTap: () => _toggleRecommendedBookmark(item.recipe),
                ),
                if (item.reasons.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final reason in item.reasons) AppBadge(label: reason, variant: AppBadgeVariant.secondary),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ProductBannerPlaceholder extends StatelessWidget {
  const _ProductBannerPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.muted,
      child: const Icon(Icons.shopping_bag_outlined, size: 24, color: AppColors.mutedForeground),
    );
  }
}

class _ProductBanner extends StatelessWidget {
  const _ProductBanner({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      onTap: () => context.push(RoutePaths.customerProductDetailOf(product.id), extra: product),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: SizedBox(
              width: 72,
              height: 72,
              child: product.imageUrl == null
                  ? const _ProductBannerPlaceholder()
                  : Image.network(
                      product.imageUrl!,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) =>
                          progress == null ? child : const _ProductBannerPlaceholder(),
                      errorBuilder: (context, error, stackTrace) => const _ProductBannerPlaceholder(),
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(product.name, style: theme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  formatVnd(product.defaultUnit?.price ?? product.price),
                  style: theme.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          AppButton(
            label: 'Thêm',
            size: AppButtonSize.sm,
            // Disabled when nothing can be bought (sold out / discontinued).
            onPressed: !product.isPurchasable
                ? null
                : () {
                    CartScope.of(context).addProduct(product);
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
                  },
          ),
        ],
      ),
    );
  }
}

/// Placeholder for a section heading (titleLarge).
class _HomeSectionTitleSkeleton extends StatelessWidget {
  const _HomeSectionTitleSkeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => AppSkeleton(width: width, height: 22, borderRadius: 11);
}

/// Placeholder for one [_ProductBanner]: 72×72 image, name + price, "Thêm"
/// button, in the same 96-tall slot as the real banner carousel.
class _ProductBannerSkeleton extends StatelessWidget {
  const _ProductBannerSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 96,
      child: Padding(
        padding: EdgeInsets.only(right: AppSpacing.sm),
        child: AppCard(
          padding: EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              AppSkeleton(width: 72, height: 72, borderRadius: AppRadius.md),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LinesSkeleton(lines: 1, lineHeight: 14),
                    SizedBox(height: 6),
                    AppSkeleton(width: 72, height: 14, borderRadius: 7),
                  ],
                ),
              ),
              SizedBox(width: AppSpacing.md),
              AppSkeleton(width: 56, height: 32, borderRadius: AppRadius.md),
            ],
          ),
        ),
      ),
    );
  }
}
