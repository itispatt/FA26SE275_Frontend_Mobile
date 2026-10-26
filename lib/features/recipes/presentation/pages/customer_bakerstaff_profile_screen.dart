import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../core/api/recipe_service.dart';
import '../../domain/entities/baker_staff_profile.dart';
import '../../domain/entities/recipe.dart';

class CustomerBakerStaffProfileScreen extends StatefulWidget {
  const CustomerBakerStaffProfileScreen({super.key, required this.bakerStaffId});

  final String bakerStaffId;

  @override
  State<CustomerBakerStaffProfileScreen> createState() => _CustomerBakerStaffProfileScreenState();
}

class _CustomerBakerStaffProfileScreenState extends State<CustomerBakerStaffProfileScreen> {
  final _recipeService = RecipeService();
  BakerStaffProfile? _profile;
  List<Recipe> _recipes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await _recipeService.getBakerStaffProfile(widget.bakerStaffId);
    final allRecipes = await _recipeService.getAll();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _recipes = allRecipes.data.where((r) => profile.recipeIds.contains(r.id)).toList();
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;

    if (_isLoading || _profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final profile = _profile!;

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
          Text('Công thức của ${profile.name}', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final recipe in _recipes)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: RecipeCard(recipe: recipe, onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: recipe)),
            ),
        ],
      ),
    );
  }
}
