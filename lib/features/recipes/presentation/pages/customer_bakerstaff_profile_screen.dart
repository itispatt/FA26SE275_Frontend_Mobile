import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/recipe.dart';
import '../../../../core/network/api_error_messages.dart';

/// Public profile of a BakerStaff, reached by tapping a recipe's author.
///
/// [name]/[avatarUrl] come straight from the tapped [Recipe] (itself sourced
/// from `RecipeResponse.user`) rather than being re-fetched here: the only
/// "get a user by id" endpoint exposed to customers is
/// `CustomerPublicProfileController`'s `GET /api/v1/customers/{userId}`,
/// which looks up a *Customer* row — a recipe author is a BAKER_STAFF
/// account, which has none, so that call 404s. There is no backend endpoint
/// for a customer to fetch a baker-staff's public profile by id at all
/// (`StaffAccountController` exists but is `hasRole('ADMIN')`-only), so this
/// screen works entirely off data the recipe already carried.
class CustomerBakerStaffProfileScreen extends StatefulWidget {
  const CustomerBakerStaffProfileScreen({super.key, required this.bakerStaffId, required this.name, this.avatarUrl});

  final String bakerStaffId;
  final String name;
  final String? avatarUrl;

  @override
  State<CustomerBakerStaffProfileScreen> createState() => _CustomerBakerStaffProfileScreenState();
}

class _CustomerBakerStaffProfileScreenState extends State<CustomerBakerStaffProfileScreen> {
  final _recipeService = RecipeService();
  List<Recipe> _recipes = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final authoredRecipes = await _recipeService.search(userId: widget.bakerStaffId, size: 50);
      if (!mounted) return;
      setState(() {
        _recipes = authoredRecipes.data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = displayErrorMessage(e, fallback: 'Không thể tải trang nhân viên làm bánh.');
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleBookmark(Recipe recipe) async {
    try {
      final isBookmarked = await _recipeService.toggleBookmark(recipe.id);
      if (!mounted) return;
      setState(() {
        _recipes = [for (final r in _recipes) r.id == recipe.id ? r.copyWith(isBookmarked: isBookmarked) : r];
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể cập nhật công thức đã lưu.'))));
    }
  }

  /// Opens the detail screen, then re-checks bookmark flags changed there.
  Future<void> _openDetail(Recipe recipe) async {
    await context.push(RoutePaths.customerRecipeDetail, extra: recipe);
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      setState(() => _recipes = [for (final r in _recipes) r.copyWith(isBookmarked: ids.contains(r.id))]);
    } catch (_) {
      // Not worth interrupting the list over a resync hiccup.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final displayName = widget.name.isNotEmpty ? widget.name : 'Không xác định';

    return Scaffold(
      appBar: AppBar(title: Text(displayName)),
      body: ListView(
        physics: _isLoading ? const NeverScrollableScrollPhysics() : null,
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Row(
            children: [
              UserAvatar(avatarUrl: widget.avatarUrl, radius: 32),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(displayName, style: theme.titleLarge)),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Công thức của $displayName', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          // Name/avatar come from the previous screen, so only the recipe
          // list needs a placeholder while it loads.
          if (_isLoading)
            Semantics(
              label: 'Đang tải công thức',
              liveRegion: true,
              child: const Column(
                children: [RecipeCardSkeleton(), SizedBox(height: AppSpacing.md), RecipeCardSkeleton()],
              ),
            )
          else if (_error != null)
            Text(_error!, style: theme.bodySmall)
          else if (_recipes.isEmpty)
            Text('Chưa có công thức nào.', style: theme.bodySmall)
          else
            for (final recipe in _recipes)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RecipeCard(
                  recipe: recipe,
                  onTap: () => _openDetail(recipe),
                  onBookmarkTap: () => _toggleBookmark(recipe),
                ),
              ),
        ],
      ),
    );
  }
}
