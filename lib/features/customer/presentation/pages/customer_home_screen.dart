import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/utils/currency_utils.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/notification_bell_button.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/skeleton.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/product_service.dart';
import '../../../../core/api/profile_service.dart';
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

  /// How many newest products the horizontal strip shows.
  static const _newestProductCount = 6;

  // Each section loads and fails on its own, so a products error never hides
  // the recommendations (and vice versa).
  List<Product> _products = [];
  bool _productsLoading = true;
  String? _productsError;

  List<RecipeRecommendationItem> _recommendations = [];
  bool _recommendationsLoading = true;
  String? _recommendationsError;

  bool _initialLoadStarted = false;

  /// Bumped per recommendations request, so a slow reply for the old allergens
  /// or diet can't overwrite the one for the new.
  int _recommendationsSeq = 0;

  /// `/recommendations/recipes` is CUSTOMER only (BE 401s guests).
  bool get _isCustomer => AuthScope.of(context).isAuthenticated;

  @override
  void initState() {
    super.initState();
    ProfileService.recommendationInputs.addListener(_onRecommendationInputsChanged);
  }

  @override
  void dispose() {
    ProfileService.recommendationInputs.removeListener(_onRecommendationInputsChanged);
    super.dispose();
  }

  /// This tab stays alive behind the others, so it has to be told that the
  /// profile changed.
  void _onRecommendationInputsChanged() {
    if (mounted && _initialLoadStarted && _isCustomer) _loadRecommendations(refresh: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Here rather than `initState`: [_isCustomer] reads an inherited widget.
    if (!_initialLoadStarted) {
      _initialLoadStarted = true;
      _loadProducts();
      if (_isCustomer) _loadRecommendations();
    }
  }

  /// [refresh] is pull-to-refresh: current content stays on screen and a
  /// failure keeps it (SnackBar) instead of swapping in the error state.
  Future<void> _loadProducts({bool refresh = false}) async {
    if (!refresh) {
      setState(() {
        _productsLoading = true;
        _productsError = null;
      });
    }
    try {
      final products = await _productService.getNewest(size: _newestProductCount);
      if (!mounted) return;
      setState(() {
        _products = products;
        _productsLoading = false;
        _productsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      final message = displayErrorMessage(e, fallback: 'Không thể tải sản phẩm mới.');
      if (refresh && _productsError == null && _products.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        return;
      }
      setState(() {
        _productsError = message;
        _productsLoading = false;
      });
    }
  }

  /// Recommendation logic is unchanged: one `getRecommendations()` call
  /// (default `count`), shown in the BE's order, each recipe carrying the
  /// response's `recommId` for attribution.
  Future<void> _loadRecommendations({bool refresh = false}) async {
    final seq = ++_recommendationsSeq;
    if (!refresh) {
      setState(() {
        _recommendationsLoading = true;
        _recommendationsError = null;
      });
    }
    try {
      final recommendations = await _recipeService.getRecommendations();
      if (!mounted || seq != _recommendationsSeq) return;
      setState(() {
        _recommendations = recommendations.recipes;
        _recommendationsLoading = false;
        _recommendationsError = null;
      });
    } catch (e) {
      if (!mounted || seq != _recommendationsSeq) return;
      final message = displayErrorMessage(e, fallback: 'Không thể tải gợi ý công thức.');
      if (refresh && _recommendationsError == null && _recommendations.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        return;
      }
      setState(() {
        _recommendationsError = message;
        _recommendationsLoading = false;
      });
    }
  }

  Future<void> _refresh() => Future.wait([
    _loadProducts(refresh: true),
    if (_isCustomer) _loadRecommendations(refresh: true),
  ]);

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

  /// Re-checks bookmark flags on the already-loaded recommendations against
  /// the server — see [RecipeService.refreshBookmarkedIds].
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

  List<Widget> _productSection() {
    // Loaded fine but nothing to show → no heading over an empty strip.
    if (!_productsLoading && _productsError == null && _products.isEmpty) return const [];
    return [
      const SizedBox(height: AppSpacing.lg),
      _SectionHeader(
        title: 'Sản phẩm mới',
        actionLabel: 'Xem tất cả',
        onAction: () => context.go(RoutePaths.customerShop),
      ),
      const SizedBox(height: AppSpacing.sm),
      if (_productsLoading)
        const _ProductStripSkeleton()
      else if (_productsError != null)
        _SectionError(message: _productsError!, onRetry: _loadProducts)
      else
        SizedBox(
          height: _ProductTile.height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            // Bleed to the screen edges so the last tile peeks out — a cue
            // that the strip scrolls.
            clipBehavior: Clip.none,
            itemCount: _products.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) => _ProductTile(product: _products[index]),
          ),
        ),
    ];
  }

  List<Widget> _recommendationSection() {
    if (!_isCustomer) return const [];
    final theme = Theme.of(context).textTheme;
    return [
      const SizedBox(height: AppSpacing.lg),
      const _SectionHeader(title: 'Gợi ý riêng cho bạn'),
      const SizedBox(height: 2),
      Text(
        'Dựa trên món bạn đã xem, trình độ và sở thích',
        style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
      ),
      const SizedBox(height: AppSpacing.md),
      if (_recommendationsLoading) ...[
        const RecipeCardSkeleton(),
        const SizedBox(height: AppSpacing.md),
        const RecipeCardSkeleton(),
      ] else if (_recommendationsError != null)
        _SectionError(message: _recommendationsError!, onRetry: _loadRecommendations)
      else if (_recommendations.isEmpty)
        const _RecommendationsEmpty()
      else
        // Same order the BE returned — never re-sorted or filtered here.
        for (final item in _recommendations) ...[
          if (item.reasons.isNotEmpty) ...[
            _ReasonLine(reasons: item.reasons),
            const SizedBox(height: AppSpacing.xs),
          ],
          RecipeCard(
            recipe: item.recipe,
            onTap: () async {
              await context.push(RoutePaths.customerRecipeDetail, extra: item.recipe);
              _syncBookmarkFlags();
            },
            onBookmarkTap: () => _toggleRecommendedBookmark(item.recipe),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Trang chủ'), actions: const [NotificationBellButton()]),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            // Static, needs no data — shown during the first load too.
            const _AiHeroCard(),
            ..._productSection(),
            ..._recommendationSection(),
          ],
        ),
      ),
    );
  }
}

/// Entry to the "Quét AI" tab (photo → recognized ingredients → recipe
/// suggestions; it also links to manual entry): a soft-tinted card (surface tint +
/// thin primary border) with an outline CTA — stands out without shouting.
class _AiHeroCard extends StatelessWidget {
  const _AiHeroCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    // `go`, not `push`: Quét AI is a shell tab — same as the bottom-nav button.
    void open() => context.go(RoutePaths.customerAiCamera);
    return Material(
      color: AppColors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        side: BorderSide(color: AppColors.primaryContainer),
      ),
      child: InkWell(
        onTap: open,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_awesome, color: AppColors.primary, size: 24),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Có nguyên liệu, chưa biết làm gì?',
                          style: theme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Chụp ảnh nguyên liệu bạn có, AI sẽ gợi ý món phù hợp.',
                          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: Alignment.centerRight,
                child: AppButton(
                  label: 'Thử ngay',
                  size: AppButtonSize.sm,
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  onPressed: open,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section heading (titleLarge) with an optional trailing text action.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.actionLabel, this.onAction});

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [Text(actionLabel!), const Icon(Icons.chevron_right, size: 18)],
            ),
          ),
      ],
    );
  }
}

/// Why the BE recommended the recipe right below — attached to its card.
class _ReasonLine extends StatelessWidget {
  const _ReasonLine({required this.reasons});

  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.auto_awesome, size: 14, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            reasons.join(' · '),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

/// Inline error for one section; the rest of the page keeps working.
class _SectionError extends StatelessWidget {
  const _SectionError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.destructive, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
          TextButton(onPressed: onRetry, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}

/// No recommendations yet (e.g. a brand-new customer with no history).
class _RecommendationsEmpty extends StatelessWidget {
  const _RecommendationsEmpty();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        children: [
          const Icon(Icons.menu_book_outlined, size: 32, color: AppColors.mutedForeground),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Xem và lưu vài công thức để nhận gợi ý riêng cho bạn.',
            textAlign: TextAlign.center,
            style: theme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Khám phá công thức',
            variant: AppButtonVariant.outline,
            onPressed: () => context.go(RoutePaths.customerRecipes),
          ),
        ],
      ),
    );
  }
}

class _ProductImagePlaceholder extends StatelessWidget {
  const _ProductImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.muted,
      child: const Icon(Icons.shopping_bag_outlined, size: 28, color: AppColors.mutedForeground),
    );
  }
}

/// Compact product card for the horizontal "Sản phẩm mới" strip: square
/// image, name, price and an add-to-cart button.
class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});

  final Product product;

  static const double width = 148;
  static const double height = 252;

  void _addToCart(BuildContext context) {
    CartScope.of(context).addProduct(product);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return SizedBox(
      width: width,
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: () => context.push(RoutePaths.customerProductDetailOf(product.id), extra: product),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
              child: AspectRatio(
                aspectRatio: 1,
                child: product.imageUrl == null
                    ? const _ProductImagePlaceholder()
                    : Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) =>
                            progress == null ? child : const _ProductImagePlaceholder(),
                        errorBuilder: (context, error, stackTrace) => const _ProductImagePlaceholder(),
                      ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.sm, AppSpacing.xs, AppSpacing.xs),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name, style: theme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const Spacer(),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            formatVnd(product.defaultUnit?.price ?? product.price),
                            style: theme.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          // Disabled when nothing can be bought (sold out / discontinued).
                          onPressed: product.isPurchasable ? () => _addToCart(context) : null,
                          icon: const Icon(Icons.add_shopping_cart_outlined, size: 20),
                          color: AppColors.primary,
                          tooltip: 'Thêm vào giỏ',
                          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Placeholder for the product strip: same tile size, two and a bit visible.
class _ProductStripSkeleton extends StatelessWidget {
  const _ProductStripSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _ProductTile.height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        clipBehavior: Clip.none,
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, _) => const SizedBox(
          width: _ProductTile.width,
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(aspectRatio: 1, child: AppSkeleton(borderRadius: 0)),
                Padding(
                  padding: EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinesSkeleton(lines: 2, lineHeight: 12),
                      SizedBox(height: AppSpacing.md),
                      AppSkeleton(width: 64, height: 14, borderRadius: 7),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
