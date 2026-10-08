import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/cart/cart_scope.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/recipe.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_badge.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_input.dart';
import '../../../shared/widgets/rating_bar.dart';
import '../../../shared/widgets/step_card.dart';

class CustomerRecipeDetailScreen extends StatefulWidget {
  const CustomerRecipeDetailScreen({super.key, required this.recipe});

  final Recipe recipe;

  @override
  State<CustomerRecipeDetailScreen> createState() => _CustomerRecipeDetailScreenState();
}

class _CustomerRecipeDetailScreenState extends State<CustomerRecipeDetailScreen> {
  final _comment = TextEditingController();
  int _myRating = 0;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recipe = widget.recipe;
    final theme = Theme.of(context).textTheme;
    final isBookmarked = mockBookmarkedRecipeIds.contains(recipe.id);

    return Scaffold(
      appBar: AppBar(
        title: Text(recipe.title),
        actions: [
          IconButton(
            icon: Icon(isBookmarked ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => setState(() {
              if (isBookmarked) {
                mockBookmarkedRecipeIds.remove(recipe.id);
              } else {
                mockBookmarkedRecipeIds.add(recipe.id);
              }
            }),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.cake_outlined, size: 40, color: AppColors.mutedForeground),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(recipe.title, style: theme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(recipe.description, style: theme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              AppBadge(label: recipe.difficulty.name, variant: AppBadgeVariant.outline),
              AppBadge(label: 'Prep ${recipe.prepTimeMinutes}m', variant: AppBadgeVariant.secondary, icon: Icons.schedule),
              AppBadge(label: 'Bake ${recipe.bakeTimeMinutes}m', variant: AppBadgeVariant.secondary, icon: Icons.local_fire_department_outlined),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          InkWell(
            onTap: () => context.push(RoutePaths.customerBakerStaffProfile, extra: recipe.bakerStaffId),
            child: Row(
              children: [
                const CircleAvatar(radius: 16, backgroundColor: AppColors.muted, child: Icon(Icons.person, size: 18)),
                const SizedBox(width: AppSpacing.sm),
                Text('By ${recipe.bakerStaffName}', style: theme.bodyMedium),
                const Spacer(),
                RatingBar(value: recipe.rating.average),
                const SizedBox(width: 4),
                Text('(${recipe.rating.count})', style: theme.bodySmall),
              ],
            ),
          ),
          const Divider(height: AppSpacing.lg),
          Text('Ingredients', style: theme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          for (final ingredient in recipe.ingredients)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  Expanded(child: Text('${ingredient.name} — ${ingredient.quantity}', style: theme.bodyMedium)),
                  if (ingredient.productId != null)
                    TextButton.icon(
                      onPressed: () {
                        final product = mockProducts.firstWhere((p) => p.id == ingredient.productId);
                        CartScope.of(context).addProduct(product);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('${product.name} added to cart')),
                        );
                      },
                      icon: const Icon(Icons.add_shopping_cart_outlined, size: 16),
                      label: const Text('Add'),
                    ),
                ],
              ),
            ),
          const Divider(height: AppSpacing.lg),
          Text('Instructions', style: theme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          for (final step in recipe.steps)
            Padding(padding: const EdgeInsets.only(bottom: AppSpacing.sm), child: StepCard(step: step)),
          const Divider(height: AppSpacing.lg),
          Text('Rate this recipe', style: theme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          RatingBar(value: _myRating.toDouble(), size: 28, onChanged: (value) => setState(() => _myRating = value)),
          const SizedBox(height: AppSpacing.sm),
          AppInput(controller: _comment, label: 'Add a comment', maxLines: 3),
          const SizedBox(height: AppSpacing.sm),
          AppButton(label: 'Post comment', onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Comment posted (mock)')));
            _comment.clear();
          }),
          const SizedBox(height: AppSpacing.lg),
          Text('Comments (${recipe.comments.length})', style: theme.titleMedium),
          for (final comment in recipe.comments)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(comment.authorName, style: theme.labelLarge),
                      const SizedBox(width: AppSpacing.xs),
                      RatingBar(value: comment.stars.toDouble(), size: 14),
                    ],
                  ),
                  Text(comment.content, style: theme.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
