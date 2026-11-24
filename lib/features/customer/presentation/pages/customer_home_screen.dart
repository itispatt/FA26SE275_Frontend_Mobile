import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../cart/presentation/cart_scope.dart';
import '../../../../core/api/product_service.dart';
import '../../../products/domain/entities/product.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../recipes/data/models/recipe_recommendation_response.dart';
import '../../../recipes/domain/entities/recipe.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final _recipeService = RecipeService();
  final _productService = ProductService();
  final _search = TextEditingController();
  String _query = '';
  String? _categoryFilter;
  List<Recipe> _recipes = [];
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

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // TEMPORARY: `/api/v1/recipes/search` stays disabled — its
      // `RecipeMapper.toDTO`/`RecipeStepMapper.toDTO` on the backend
      // lazy-load each recipe's images/tools/ingredients/steps (and each
      // step's own images/ingredients/tools) one collection at a time, an
      // N+1 that's taken 5-7s+ for a 30-item page and pushed the home screen
      // past Dio's 15s receiveTimeout. Re-enable once that's fixed
      // server-side (e.g. an `@EntityGraph`/`JOIN FETCH` on the search
      // query, or a slimmer list DTO that skips steps/ingredients/tools).
      //
      // `/recommendations/recipes` is re-enabled: manual Postman test timed
      // it at ~0.5s for the max allowed `count=20`, well under the N+1
      // numbers above, so it isn't hitting the same lazy-load path. CUSTOMER
      // only (BE 401s guests), hence the `isAuthenticated` gate.
      final isCustomer = AuthScope.of(context).isAuthenticated;
      final products = await _productService.getAll();
      final recommendations = isCustomer ? await _recipeService.getRecommendations() : null;
      if (!mounted) return;
      setState(() {
        _recipes = [];
        _products = products.data;
        _recommendations = recommendations?.recipes ?? [];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải trang chủ: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _refresh() => _load();

  List<Recipe> get _filtered {
    return _recipes.where((recipe) {
      final matchesQuery = matchesSearch(recipe.title, _query);
      final matchesCategory = _categoryFilter == null || recipe.category == _categoryFilter;
      return matchesQuery && matchesCategory;
    }).toList();
  }

  void _applySearch() => setState(() => _query = _search.text);

  Future<void> _toggleBookmark(Recipe recipe) async {
    try {
      final isBookmarked = await _recipeService.toggleBookmark(recipe.id);
      if (!mounted) return;
      setState(() {
        _recipes = [
          for (final r in _recipes) if (r.id == recipe.id) r.copyWith(isBookmarked: isBookmarked) else r,
        ];
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  /// Re-checks bookmark flags on the already-loaded [_recipes] against the
  /// server — see [RecipeService.refreshBookmarkedIds].
  Future<void> _syncBookmarkFlags() async {
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      setState(() {
        _recipes = [for (final r in _recipes) r.copyWith(isBookmarked: ids.contains(r.id))];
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Trang chủ')),
        body: Center(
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
      );
    }

    final theme = Theme.of(context).textTheme;
    final categories = _recipes.map((r) => r.category).where((c) => c.isNotEmpty).toSet().toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Trang chủ')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm công thức...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _applySearch),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _applySearch(),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              onTap: () => context.go(RoutePaths.customerAiIngredients),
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
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Sản phẩm nổi bật', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 96,
              child: PageView.builder(
                itemCount: _products.length > 3 ? 3 : _products.length,
                itemBuilder: (context, index) =>
                    Padding(padding: const EdgeInsets.only(right: AppSpacing.sm), child: _ProductBanner(product: _products[index])),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Danh mục', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FilterChip(
                      label: const Text('Tất cả'),
                      selected: _categoryFilter == null,
                      onSelected: (_) => setState(() => _categoryFilter = null),
                    ),
                  ),
                  for (final category in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: FilterChip(
                        label: Text(category),
                        selected: _categoryFilter == category,
                        onSelected: (selected) => setState(() => _categoryFilter = selected ? category : null),
                      ),
                    ),
                ],
              ),
            ),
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
                    children: [for (final reason in item.reasons) AppBadge(label: reason, variant: AppBadgeVariant.secondary)],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
              ],
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Đề xuất cho bạn', style: theme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text('Lựa chọn từ công cụ đề xuất AI của chúng tôi', style: theme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            if (_filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(child: Text('Không tìm thấy công thức nào', style: theme.bodyMedium)),
              )
            else
              for (final recipe in _filtered) ...[
                RecipeCard(
                  recipe: recipe,
                  onTap: () async {
                    await context.push(RoutePaths.customerRecipeDetail, extra: recipe);
                    _syncBookmarkFlags();
                  },
                  onBookmarkTap: () => _toggleBookmark(recipe),
                ),
                const SizedBox(height: AppSpacing.md),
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
      onTap: () => context.push(RoutePaths.customerProductDetail, extra: product),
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
                      loadingBuilder: (context, child, progress) => progress == null ? child : const _ProductBannerPlaceholder(),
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
                  '${product.price.toStringAsFixed(0)}₫',
                  style: theme.bodyMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          AppButton(
            label: 'Thêm',
            size: AppButtonSize.sm,
            onPressed: () {
              CartScope.of(context).addProduct(product);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Đã thêm ${product.name} vào giỏ hàng')));
            },
          ),
        ],
      ),
    );
  }
}
