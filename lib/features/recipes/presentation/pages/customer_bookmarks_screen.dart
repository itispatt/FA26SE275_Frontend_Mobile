import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/skeleton.dart';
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
  /// Always newest bookmark first; [_oldestFirst] only flips the display.
  List<Recipe> _bookmarked = [];
  bool _oldestFirst = false;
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

  /// Opens the detail screen, then applies bookmark changes made there
  /// without refetching every recipe.
  Future<void> _openDetail(Recipe recipe) async {
    await context.push(RoutePaths.customerRecipeDetail, extra: recipe);
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      final byId = {for (final r in _bookmarked) r.id: r};
      if (ids.any((id) => !byId.containsKey(id))) {
        await _load();
        return;
      }
      setState(() => _bookmarked = [for (final id in ids) byId[id]!]);
    } catch (_) {
      // Keep the current list over a resync hiccup.
    }
  }

  Widget _buildSortChip(String label, {required bool oldestFirst}) {
    return AppChip.choice(
      label: label,
      selected: _oldestFirst == oldestFirst,
      onSelected: (_) => setState(() => _oldestFirst = oldestFirst),
    );
  }

  Widget _buildList() {
    final recipes = _oldestFirst ? _bookmarked.reversed.toList() : _bookmarked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, 0),
          child: Wrap(
            spacing: AppSpacing.xs,
            children: [
              _buildSortChip('Mới nhất', oldestFirst: false),
              _buildSortChip('Cũ nhất', oldestFirst: true),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            // A new key per order starts the re-sorted list from the top.
            key: ValueKey(_oldestFirst),
            padding: const EdgeInsets.all(AppSpacing.base),
            itemCount: recipes.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) {
              final recipe = recipes[index];
              return RecipeCard(
                key: ValueKey(recipe.id),
                recipe: recipe,
                isBookmarked: true,
                onTap: () => _openDetail(recipe),
                onBookmarkTap: () => _removeBookmark(recipe),
              );
            },
          ),
        ),
      ],
    );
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The two sort chips.
                    const Padding(
                      padding: EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, 0),
                      child: Row(
                        children: [
                          AppSkeleton(width: 80, height: 28, borderRadius: AppRadius.full),
                          SizedBox(width: AppSpacing.xs),
                          AppSkeleton(width: 68, height: 28, borderRadius: AppRadius.full),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.base),
                        itemCount: 3,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                        itemBuilder: (_, _) => const RecipeCardSkeleton(),
                      ),
                    ),
                  ],
                ),
              )
            : StateMessage.error(message: _error!, onRetry: _load),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('Công thức đã lưu (${_bookmarked.length})')),
      body: _bookmarked.isEmpty
          ? const StateMessage(icon: Icons.bookmark_border, message: 'Chưa có công thức đã lưu')
          : _buildList(),
    );
  }
}
