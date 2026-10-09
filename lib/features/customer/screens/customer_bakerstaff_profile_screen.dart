import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/user.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/recipe_card.dart';

class CustomerBakerStaffProfileScreen extends StatelessWidget {
  const CustomerBakerStaffProfileScreen({super.key, required this.bakerStaffId});

  final String bakerStaffId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final profile = mockBakerStaff.firstWhere(
      (b) => b.id == bakerStaffId,
      orElse: () => const BakerStaffProfile(id: '', name: 'Unknown', bio: ''),
    );
    final recipes = mockRecipes.where((r) => profile.recipeIds.contains(r.id)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(profile.name)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Row(
            children: [
              const CircleAvatar(radius: 32, backgroundColor: AppColors.muted, child: Icon(Icons.person, size: 32)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.name, style: theme.titleLarge),
                    Text(profile.bio, style: theme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Recipes by ${profile.name}', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final recipe in recipes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: RecipeCard(
                recipe: recipe,
                isBookmarked: mockBookmarkedRecipeIds.contains(recipe.id),
                onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe),
              ),
            ),
        ],
      ),
    );
  }
}
