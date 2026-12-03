import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/ingredient_picker.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../core/api/recipe_service.dart';
import '../../data/models/recipe_suggestion_models.dart';
import '../../domain/entities/recipe.dart';
import 'customer_recipe_detail_screen.dart' show FullRecipeDetail;
import '../../../../core/network/api_error_messages.dart';

/// `GET /recipe-suggestions/ingredients` (manual pick, via [IngredientPicker])
/// + `/images/recognize` (via [RoutePaths.customerAiCamera]) both feed the
/// same `_selected` ingredient-id list, which [_submit] sends to
/// `POST /recipe-suggestions` for coverage-ranked recipe matches.
class CustomerAiIngredientScreen extends StatefulWidget {
  const CustomerAiIngredientScreen({super.key, this.initialSelected});

  /// Ingredients detected by [RoutePaths.customerAiCamera] when it reached
  /// this screen via `context.push` + `extra` rather than a pop result (i.e.
  /// the camera was opened directly as the AI-Scan shell tab).
  final List<SelectedIngredient>? initialSelected;

  @override
  State<CustomerAiIngredientScreen> createState() => _CustomerAiIngredientScreenState();
}

class _CustomerAiIngredientScreenState extends State<CustomerAiIngredientScreen> {
  final _recipeService = RecipeService();
  late List<SelectedIngredient> _selected = widget.initialSelected ?? [];
  List<_RecipeMatch>? _results;
  bool _isSearching = false;
  String? _error;

  Future<void> _submit() async {
    setState(() {
      _isSearching = true;
      _error = null;
    });
    try {
      final suggestion = await _recipeService.suggestRecipes(_selected.map((i) => i.id).toList());
      final recipes = await Future.wait(suggestion.recipes.map((m) => _recipeService.getById(m.recipeId)));
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _results = [
          for (var i = 0; i < suggestion.recipes.length; i++) _RecipeMatch(recipe: recipes[i], match: suggestion.recipes[i]),
        ];
      });
      if (suggestion.warnings.isNotEmpty) _showWarningsSheet(suggestion.warnings);
    } on RecipeSuggestionApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSearching = false);
      _showSuggestionErrorSheet(e);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _error = displayErrorMessage(e, fallback: 'Không thể tìm công thức.');
      });
    }
  }

  /// `POST /recipe-suggestions` only ever fails with 400 (an invalid/removed
  /// ingredient id) in practice, so this just surfaces the message with a
  /// way forward — back to [IngredientPicker] to fix the selection — rather
  /// than a bare inline error.
  Future<void> _showSuggestionErrorSheet(RecipeSuggestionApiException e) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base + MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.error_outline, color: AppColors.destructive),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text('Không thể tìm công thức', style: theme.titleMedium)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(e.message, style: theme.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              AppButton(label: 'Đã hiểu', onPressed: () => Navigator.of(sheetContext).pop()),
            ],
          ),
        );
      },
    );
  }

  /// Non-fatal notices from `POST /recipe-suggestions`'s `warnings` (e.g.
  /// duplicate ingredient ids merged before matching) — shown once after a
  /// successful suggestion, alongside the results rather than blocking them.
  Future<void> _showWarningsSheet(List<String> warnings) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base + MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.info_outline, color: AppColors.secondaryForeground),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text('Lưu ý', style: theme.titleMedium)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final warning in warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text('• $warning', style: theme.bodyMedium),
                ),
              const SizedBox(height: AppSpacing.md),
              AppButton(label: 'Đã hiểu', onPressed: () => Navigator.of(sheetContext).pop()),
            ],
          ),
        );
      },
    );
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
          IngredientPicker(selected: _selected, onChanged: (value) => setState(() => _selected = value)),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Dùng máy ảnh',
                  variant: AppButtonVariant.outline,
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  onPressed: () async {
                    final detected = await context.push<List<SelectedIngredient>>(RoutePaths.customerAiCamera);
                    if (detected != null && detected.isNotEmpty) {
                      setState(() => _selected = {..._selected, ...detected}.toList());
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  label: _isSearching ? 'Đang tìm…' : 'Tìm công thức',
                  isLoading: _isSearching,
                  onPressed: (_isSearching || _selected.isEmpty) ? null : _submit,
                ),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_error!, style: theme.bodyMedium?.copyWith(color: AppColors.destructive)),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (_results != null) ...[
            Text('Công thức phù hợp (${_results!.length})', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (final result in _results!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RecipeCard(
                      recipe: result.recipe,
                      // Already the full `GET /recipes/{id}` payload — don't refetch.
                      onTap: () => context.push(RoutePaths.customerRecipeDetail, extra: FullRecipeDetail(result.recipe)),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppBadge(
                      label:
                          '${(result.match.coverage * 100).round()}% khớp · có ${result.match.matchedIngredientCount}/${result.match.totalIngredientCount} nguyên liệu',
                      variant: AppBadgeVariant.primary,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _IngredientStatusRow(
                      icon: Icons.check_circle,
                      color: AppColors.accent,
                      title: 'Đã có',
                      items: result.match.matchedIngredients,
                      emptyText: 'Chưa có nguyên liệu nào',
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _IngredientStatusRow(
                      icon: Icons.cancel,
                      color: AppColors.destructive,
                      title: 'Còn thiếu',
                      items: result.match.missingIngredients,
                      emptyText: 'Đã đủ nguyên liệu!',
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// One labelled line of ingredient names (have / missing) under a result card.
class _IngredientStatusRow extends StatelessWidget {
  const _IngredientStatusRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.items,
    required this.emptyText,
  });

  final IconData icon;
  final Color color;
  final String title;
  final List<String> items;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '$title: ', style: theme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
                TextSpan(text: items.isEmpty ? emptyText : items.join(', '), style: theme.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RecipeMatch {
  const _RecipeMatch({required this.recipe, required this.match});

  final Recipe recipe;
  final SuggestedRecipeMatch match;
}
