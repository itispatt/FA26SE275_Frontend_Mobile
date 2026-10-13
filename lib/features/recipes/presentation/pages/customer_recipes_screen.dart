import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../data/datasources/recipe_service.dart';
import '../../domain/entities/recipe.dart';

class CustomerRecipesScreen extends StatefulWidget {
  const CustomerRecipesScreen({super.key});

  @override
  State<CustomerRecipesScreen> createState() => _CustomerRecipesScreenState();
}

class _CustomerRecipesScreenState extends State<CustomerRecipesScreen> {
  final _recipeService = RecipeService();
  final _search = TextEditingController();
  String? _categoryFilter;
  RecipeDifficulty? _difficultyFilter;
  List<Recipe> _recipes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final response = await _recipeService.getAll();
    if (!mounted) return;
    setState(() {
      _recipes = response.data;
      _isLoading = false;
    });
  }

  List<Recipe> get _filtered {
    final query = _search.text.trim().toLowerCase();
    return _recipes.where((recipe) {
      final matchesQuery =
          query.isEmpty ||
          recipe.title.toLowerCase().contains(query) ||
          recipe.ingredients.any((i) => i.name.toLowerCase().contains(query));
      final matchesCategory = _categoryFilter == null || recipe.category == _categoryFilter;
      final matchesDifficulty = _difficultyFilter == null || recipe.difficulty == _difficultyFilter;
      return matchesQuery && matchesCategory && matchesDifficulty;
    }).toList();
  }

  Future<void> _toggleBookmark(Recipe recipe) async {
    final isBookmarked = await _recipeService.toggleBookmark(recipe.id);
    if (!mounted) return;
    setState(() {
      _recipes = [
        for (final r in _recipes) if (r.id == recipe.id) r.copyWith(isBookmarked: isBookmarked) else r,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final categories = _recipes.map((r) => r.category).toSet().toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Recipes')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(hintText: 'Search by name or ingredient', prefixIcon: Icon(Icons.search)),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              children: [
                for (final category in categories)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FilterChip(
                      label: Text(category),
                      selected: _categoryFilter == category,
                      onSelected: (selected) => setState(() => _categoryFilter = selected ? category : null),
                    ),
                  ),
                for (final difficulty in RecipeDifficulty.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FilterChip(
                      label: Text(difficulty.name),
                      selected: _difficultyFilter == difficulty,
                      onSelected: (selected) => setState(() => _difficultyFilter = selected ? difficulty : null),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.base),
              itemCount: _filtered.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final recipe = _filtered[index];
                return RecipeCard(
                  recipe: recipe,
                  onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe),
                  onBookmarkTap: () => _toggleBookmark(recipe),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
