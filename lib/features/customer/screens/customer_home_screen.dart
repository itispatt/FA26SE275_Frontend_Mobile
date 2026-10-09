import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/cart/cart_scope.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/product.dart';
import '../../../core/models/recipe.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/recipe_card.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  final _search = TextEditingController();
  String? _categoryFilter;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async => Future<void>.delayed(const Duration(milliseconds: 500));

  List<Recipe> get _filtered {
    final query = _search.text.trim().toLowerCase();
    return mockRecipes.where((recipe) {
      final matchesQuery = query.isEmpty || recipe.title.toLowerCase().contains(query);
      final matchesCategory = _categoryFilter == null || recipe.category == _categoryFilter;
      return matchesQuery && matchesCategory;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final categories = mockRecipes.map((r) => r.category).where((c) => c.isNotEmpty).toSet().toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            TextField(
              controller: _search,
              decoration: const InputDecoration(hintText: 'Search recipes...', prefixIcon: Icon(Icons.search)),
              onChanged: (_) => setState(() {}),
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
                        Text('What can I bake with this?', style: theme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text('Tell us your ingredients and let AI suggest recipes.', style: theme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Featured products', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 96,
              child: PageView.builder(
                itemCount: mockProducts.length > 3 ? 3 : mockProducts.length,
                itemBuilder: (context, index) => Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: _ProductBanner(product: mockProducts[index]),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Categories', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FilterChip(
                      label: const Text('All'),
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
            const SizedBox(height: AppSpacing.lg),
            Text('Recommended for you', style: theme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text('Picks from our AI recommendation engine', style: theme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            if (_filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
                child: Center(child: Text('No recipes found', style: theme.bodyMedium)),
              )
            else
              for (final recipe in _filtered) ...[
                RecipeCard(
                  recipe: recipe,
                  onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe),
                  onBookmarkTap: () => setState(() {
                    if (mockBookmarkedRecipeIds.contains(recipe.id)) {
                      mockBookmarkedRecipeIds.remove(recipe.id);
                    } else {
                      mockBookmarkedRecipeIds.add(recipe.id);
                    }
                  }),
                ),
                const SizedBox(height: AppSpacing.md),
              ],
          ],
        ),
      ),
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
            child: Container(
              width: 72,
              height: 72,
              color: AppColors.muted,
              child: const Icon(Icons.shopping_bag_outlined, size: 24, color: AppColors.mutedForeground),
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
            label: 'Add',
            size: AppButtonSize.sm,
            onPressed: () {
              CartScope.of(context).addProduct(product);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('${product.name} added to cart')),
              );
            },
          ),
        ],
      ),
    );
  }
}
