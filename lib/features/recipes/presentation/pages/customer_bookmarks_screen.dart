import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/recipe.dart';
import '../../../../core/network/api_error_messages.dart';

class CustomerBookmarksScreen extends StatefulWidget {
  const CustomerBookmarksScreen({super.key});

  @override
  State<CustomerBookmarksScreen> createState() => _CustomerBookmarksScreenState();
}

class _CustomerBookmarksScreenState extends State<CustomerBookmarksScreen> {
  final _recipeService = RecipeService();
  List<Recipe> _bookmarked = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bookmarked = await _recipeService.getBookmarked();
      if (!mounted) return;
      setState(() {
        _bookmarked = bookmarked;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể tải công thức đã lưu.'))));
    }
  }

  Future<void> _removeBookmark(Recipe recipe) async {
    try {
      await _recipeService.toggleBookmark(recipe.id);
      if (!mounted) return;
      setState(() => _bookmarked = _bookmarked.where((r) => r.id != recipe.id).toList());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể bỏ lưu công thức.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: Text('Công thức đã lưu (${_bookmarked.length})')),
      body: _bookmarked.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bookmark_border, size: 40, color: AppColors.mutedForeground),
                  const SizedBox(height: AppSpacing.md),
                  Text('Chưa có công thức đã lưu', style: theme.bodyMedium),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.base),
              itemCount: _bookmarked.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final recipe = _bookmarked[index];
                return RecipeCard(
                  recipe: recipe,
                  isBookmarked: true,
                  onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe),
                  onBookmarkTap: () => _removeBookmark(recipe),
                );
              },
            ),
    );
  }
}
