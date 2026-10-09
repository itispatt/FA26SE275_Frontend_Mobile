import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/recipe_card.dart';

class CustomerBookmarksScreen extends StatefulWidget {
  const CustomerBookmarksScreen({super.key});

  @override
  State<CustomerBookmarksScreen> createState() => _CustomerBookmarksScreenState();
}

class _CustomerBookmarksScreenState extends State<CustomerBookmarksScreen> {
  @override
  Widget build(BuildContext context) {
    final bookmarked = mockRecipes.where((r) => mockBookmarkedRecipeIds.contains(r.id)).toList();
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text('Saved recipes (${bookmarked.length})')),
      body: bookmarked.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bookmark_border, size: 40, color: AppColors.mutedForeground),
                  const SizedBox(height: AppSpacing.md),
                  Text('No saved recipes yet', style: theme.bodyMedium),
                ],
              ),
            )
          : GridView.builder(
              padding: const EdgeInsets.all(AppSpacing.base),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: AppSpacing.md,
                crossAxisSpacing: AppSpacing.md,
                childAspectRatio: 0.78,
              ),
              itemCount: bookmarked.length,
              itemBuilder: (context, index) {
                final recipe = bookmarked[index];
                return RecipeCard(
                  recipe: recipe,
                  isBookmarked: true,
                  onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe),
                  onBookmarkTap: () => setState(() => mockBookmarkedRecipeIds.remove(recipe.id)),
                );
              },
            ),
    );
  }
}
