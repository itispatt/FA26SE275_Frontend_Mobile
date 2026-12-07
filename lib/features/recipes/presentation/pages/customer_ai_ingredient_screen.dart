import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/ingredient_picker.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/state_message.dart';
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

  Future<void> _toggleBookmark(Recipe recipe) async {
    try {
      final isBookmarked = await _recipeService.toggleBookmark(recipe.id);
      if (!mounted) return;
      _applyBookmarkFlags((r) => r.id == recipe.id ? isBookmarked : r.isBookmarked);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(displayErrorMessage(e, fallback: 'Không thể cập nhật công thức đã lưu.'))));
    }
  }

  /// Opens the detail screen, then re-checks bookmark flags changed there.
  Future<void> _openDetail(Recipe recipe) async {
    // Already the full `GET /recipes/{id}` payload — don't refetch.
    await context.push(RoutePaths.customerRecipeDetail, extra: FullRecipeDetail(recipe));
    try {
      final ids = await _recipeService.refreshBookmarkedIds();
      if (!mounted) return;
      _applyBookmarkFlags((r) => ids.contains(r.id));
    } catch (_) {
      // Not worth interrupting the results over a resync hiccup.
    }
  }

  void _applyBookmarkFlags(bool Function(Recipe) isBookmarked) {
    setState(() {
      _results = _results == null
          ? null
          : [
              for (final m in _results!)
                _RecipeMatch(recipe: m.recipe.copyWith(isBookmarked: isBookmarked(m.recipe)), match: m.match),
            ];
    });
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
                    final detected = await context.push<List<SelectedIngredient>>(RoutePaths.customerAiScan);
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
          // The response's `warnings` are English text, so they aren't shown:
          // the two the BE sends are covered by this empty state and the
          // coverage note below.
          if (_results != null && _results!.isEmpty)
            const StateMessage(icon: Icons.search_off, message: 'Chưa có công thức nào phù hợp với nguyên liệu bạn chọn.'),
          if (_results != null && _results!.isNotEmpty) ...[
            Text('Công thức phù hợp (${_results!.length})', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Tỷ lệ khớp chỉ tính theo loại nguyên liệu, chưa kiểm tra số lượng.',
              style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
            ),
            const SizedBox(height: AppSpacing.sm),
            // BE order (coverage-ranked) — not re-sorted here.
            for (final result in _results!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RecipeCard(
                  recipe: result.recipe,
                  onTap: () => _openDetail(result.recipe),
                  onBookmarkTap: () => _toggleBookmark(result.recipe),
                  footer: _MatchSummary(match: result.match),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Ingredient match for one suggested recipe, shown inside its card: count +
/// percentage, a progress bar colored by how much the user already has, then
/// the have / missing ingredients as chips.
class _MatchSummary extends StatelessWidget {
  const _MatchSummary({required this.match});

  final SuggestedRecipeMatch match;

  /// ≥ 80% → success, ≥ 50% → warning, otherwise neutral.
  Color get _tone {
    if (match.coverage >= 0.8) return AppColors.success;
    if (match.coverage >= 0.5) return AppColors.warning;
    return AppColors.mutedForeground;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final percent = (match.coverage * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Có ${match.matchedIngredientCount}/${match.totalIngredientCount} nguyên liệu',
                style: theme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text('$percent%', style: theme.labelLarge?.copyWith(color: _tone, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          label: 'Khớp $percent phần trăm',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: match.coverage.clamp(0.0, 1.0),
              minHeight: 6,
              color: _tone,
              backgroundColor: AppColors.muted,
            ),
          ),
        ),
        if (match.matchedIngredients.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [for (final name in match.matchedIngredients) _IngredientChip(label: name, have: true)],
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        if (match.missingIngredients.isEmpty)
          Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: AppColors.success),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Đã đủ nguyên liệu!',
                style: theme.bodySmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
              ),
            ],
          )
        else ...[
          Text('Còn thiếu', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [for (final name in match.missingIngredients) _IngredientChip(label: name, have: false)],
          ),
        ],
      ],
    );
  }
}

/// Have → green tint with a check; missing → red tint with a cross, so the
/// two lists read as a matching pair.
class _IngredientChip extends StatelessWidget {
  const _IngredientChip({required this.label, required this.have});

  final String label;
  final bool have;

  @override
  Widget build(BuildContext context) {
    final color = have ? AppColors.success : AppColors.destructive;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(have ? Icons.check : Icons.close, size: 14, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}

class _RecipeMatch {
  const _RecipeMatch({required this.recipe, required this.match});

  final Recipe recipe;
  final SuggestedRecipeMatch match;
}
