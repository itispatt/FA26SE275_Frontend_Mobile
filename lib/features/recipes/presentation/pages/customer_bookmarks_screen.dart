import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/state_message.dart';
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
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final bookmarked = await _recipeService.getBookmarked();
      if (!mounted) return;
      setState(() {
        _bookmarked = bookmarked;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      // A failed load gets its own error state — falling through to the
      // empty list would wrongly tell the user they have no saved recipes.
      setState(() {
        _isLoading = false;
        _error = displayErrorMessage(e, fallback: 'Không thể tải công thức đã lưu.');
      });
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
    // AppBar (and back button) stays up while loading and on error, so the
    // screen is never a dead end.
    if (_isLoading || _error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Công thức đã lưu')),
        body: _isLoading
            ? Semantics(
                label: 'Đang tải công thức đã lưu',
                liveRegion: true,
                child: ListView.separated(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.base),
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (_, _) => const RecipeCardSkeleton(),
                ),
              )
            : StateMessage.error(message: _error!, onRetry: _load),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('Công thức đã lưu (${_bookmarked.length})')),
      body: _bookmarked.isEmpty
          ? const StateMessage(icon: Icons.bookmark_border, message: 'Chưa có công thức đã lưu')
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
