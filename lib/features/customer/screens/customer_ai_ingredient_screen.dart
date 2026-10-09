import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/mock/mock_catalog.dart';
import '../../../core/models/recipe.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/recipe_card.dart';
import '../../../shared/widgets/tag_input.dart';

class CustomerAiIngredientScreen extends StatefulWidget {
  const CustomerAiIngredientScreen({super.key});

  @override
  State<CustomerAiIngredientScreen> createState() => _CustomerAiIngredientScreenState();
}

class _CustomerAiIngredientScreenState extends State<CustomerAiIngredientScreen> {
  List<String> _ingredients = [];
  List<Recipe>? _results;
  bool _isSearching = false;

  Future<void> _submit() async {
    setState(() => _isSearching = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    final query = _ingredients.map((i) => i.toLowerCase()).toList();
    setState(() {
      _isSearching = false;
      _results = query.isEmpty
          ? mockRecipes
          : mockRecipes
              .where((r) => r.ingredients.any((i) => query.any((q) => i.name.toLowerCase().contains(q))))
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('What can I bake?')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Add the ingredients you have', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TagInput(tags: _ingredients, onChanged: (tags) => setState(() => _ingredients = tags)),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Use camera',
                  variant: AppButtonVariant.outline,
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  onPressed: () async {
                    final detected = await context.push<List<String>>(RoutePaths.customerAiCamera);
                    if (detected != null) setState(() => _ingredients = {..._ingredients, ...detected}.toList());
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  label: _isSearching ? 'Searching…' : 'Find recipes',
                  isLoading: _isSearching,
                  onPressed: _isSearching ? null : _submit,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_results != null) ...[
            Text('Matching recipes (${_results!.length})', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (final recipe in _results!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RecipeCard(
                  recipe: recipe,
                  isBookmarked: mockBookmarkedRecipeIds.contains(recipe.id),
                  onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
