import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/tag_input.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/recipe.dart';

class CustomerAiIngredientScreen extends StatefulWidget {
  const CustomerAiIngredientScreen({super.key});

  @override
  State<CustomerAiIngredientScreen> createState() => _CustomerAiIngredientScreenState();
}

class _CustomerAiIngredientScreenState extends State<CustomerAiIngredientScreen> {
  final _recipeService = RecipeService();
  List<String> _ingredients = [];
  List<Recipe>? _results;
  bool _isSearching = false;

  Future<void> _submit() async {
    setState(() => _isSearching = true);
    final response = await _recipeService.getAll();
    if (!mounted) return;
    final query = _ingredients.map((i) => i.toLowerCase()).toList();
    setState(() {
      _isSearching = false;
      _results = query.isEmpty
          ? response.data
          : response.data.where((r) => r.ingredients.any((i) => query.any((q) => i.name.toLowerCase().contains(q)))).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Mình có thể làm món gì?')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Thêm các nguyên liệu bạn có', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TagInput(tags: _ingredients, onChanged: (tags) => setState(() => _ingredients = tags)),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Dùng máy ảnh',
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
                  label: _isSearching ? 'Đang tìm…' : 'Tìm công thức',
                  isLoading: _isSearching,
                  onPressed: _isSearching ? null : _submit,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_results != null) ...[
            Text('Công thức phù hợp (${_results!.length})', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (final recipe in _results!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RecipeCard(recipe: recipe, onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe)),
              ),
          ],
        ],
      ),
    );
  }
}
