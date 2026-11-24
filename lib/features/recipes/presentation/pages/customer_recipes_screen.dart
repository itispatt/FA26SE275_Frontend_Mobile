import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/bookmark_icon_button.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/recipe.dart';

class CustomerRecipesScreen extends StatefulWidget {
  const CustomerRecipesScreen({super.key});

  @override
  State<CustomerRecipesScreen> createState() => _CustomerRecipesScreenState();
}

class _CustomerRecipesScreenState extends State<CustomerRecipesScreen> {
  final _recipeService = RecipeService();
  final _search = TextEditingController();
  RecipeDifficulty? _difficultyFilter;
  List<Recipe> _recipes = [];
  bool _isLoading = true;
  String? _error;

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
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final response = await _recipeService.search(query: _search.text, difficulty: _difficultyFilter);
      if (!mounted) return;
      setState(() {
        _recipes = response.data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải công thức. Kéo để thử lại.';
        _isLoading = false;
      });
    }
  }

  void _applySearch() => _load();

  void _setDifficultyFilter(RecipeDifficulty? difficulty) {
    setState(() => _difficultyFilter = difficulty);
    _load();
  }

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

  /// Re-checks bookmark flags on the already-loaded [_recipes] against the
  /// server, for when the user comes back from the saved-recipes screen or a
  /// recipe detail screen having changed a bookmark there — see
  /// [RecipeService.refreshBookmarkedIds].
  Future<void> _syncBookmarkFlags() async {
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      setState(() {
        _recipes = [for (final r in _recipes) r.copyWith(isBookmarked: ids.contains(r.id))];
      });
    } catch (_) {
      // Not worth interrupting the list over a resync hiccup.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Công thức'),
        actions: [BookmarkIconButton(onReturn: _syncBookmarkFlags)],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Tìm công thức theo tên',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _applySearch),
              ),
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _applySearch(),
            ),
          ),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              children: [
                for (final difficulty in RecipeDifficulty.values)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FilterChip(
                      label: Text(difficulty.label),
                      selected: _difficultyFilter == difficulty,
                      onSelected: (selected) => _setDifficultyFilter(selected ? difficulty : null),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            SizedBox(
              height: 300,
              child: Center(child: Text(_error!, textAlign: TextAlign.center)),
            ),
          ],
        ),
      );
    }
    if (_recipes.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: const [
            SizedBox(height: 300, child: Center(child: Text('Không tìm thấy công thức nào'))),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.base),
        itemCount: _recipes.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          final recipe = _recipes[index];
          return RecipeCard(
            recipe: recipe,
            onTap: () async {
              await context.push(RoutePaths.customerRecipeDetail, extra: recipe);
              _syncBookmarkFlags();
            },
            onBookmarkTap: () => _toggleBookmark(recipe),
          );
        },
      ),
    );
  }
}
