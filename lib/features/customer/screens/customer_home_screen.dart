import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/recipe_card.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  Future<void> _refresh() async => Future<void>.delayed(const Duration(milliseconds: 500));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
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
            Text('Recommended for you', style: theme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text('Picks from our AI recommendation engine', style: theme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            for (final recipe in mockRecipes) ...[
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
