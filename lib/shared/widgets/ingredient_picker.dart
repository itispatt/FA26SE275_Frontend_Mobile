import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api/recipe_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/recipes/data/models/recipe_suggestion_models.dart';
import 'app_chip.dart';

/// Chip list of chosen [SelectedIngredient]s + a search box that autocompletes
/// against `GET /recipe-suggestions/ingredients` (debounced), for screens
/// that need real catalog ingredient ids rather than free-text tags.
class IngredientPicker extends StatefulWidget {
  const IngredientPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.hintText,
    this.maxCount = maxSuggestionIngredients,
  });

  final List<SelectedIngredient> selected;
  final ValueChanged<List<SelectedIngredient>> onChanged;
  final String? hintText;

  /// Once [selected] holds this many, the search box is disabled.
  final int maxCount;

  @override
  State<IngredientPicker> createState() => _IngredientPickerState();
}

/// BE `keyword` limit of `GET /recipe-suggestions/ingredients`.
const _maxKeywordLength = 150;

class _IngredientPickerState extends State<IngredientPicker> {
  final _recipeService = RecipeService();

  /// Bumped per search, so a slow older response can't replace a newer one.
  int _searchSeq = 0;
  final _controller = TextEditingController();
  Timer? _debounce;
  List<IngredientCandidate> _suggestions = const [];
  bool _isSearching = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      _searchSeq++;
      setState(() {
        _isSearching = false;
        _suggestions = const [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(query));
  }

  Future<void> _search(String query) async {
    final seq = ++_searchSeq;
    setState(() => _isSearching = true);
    try {
      final results = await _recipeService.searchIngredients(keyword: query);
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _isSearching = false;
        _suggestions = results;
      });
    } catch (_) {
      if (!mounted || seq != _searchSeq) return;
      setState(() {
        _isSearching = false;
        _suggestions = const [];
      });
    }
  }

  void _pick(IngredientCandidate candidate) {
    _addIngredient(SelectedIngredient(id: candidate.ingredientId, name: candidate.ingredientName));
  }

  void _addIngredient(SelectedIngredient ingredient) {
    if (widget.selected.contains(ingredient) || _isFull) return;
    widget.onChanged([...widget.selected, ingredient]);
    _controller.clear();
    _searchSeq++;
    setState(() {
      _isSearching = false;
      _suggestions = const [];
    });
  }

  bool get _isFull => widget.selected.length >= widget.maxCount;

  void _remove(SelectedIngredient ingredient) {
    widget.onChanged(widget.selected.where((i) => i != ingredient).toList());
  }

  @override
  Widget build(BuildContext context) {
    final isFull = _isFull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.selected.isNotEmpty)
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final ingredient in widget.selected)
                AppChip.removable(label: ingredient.name, onDeleted: () => _remove(ingredient), muted: true),
            ],
          ),
        if (widget.selected.isNotEmpty) const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _controller,
          enabled: !isFull,
          inputFormatters: [LengthLimitingTextInputFormatter(_maxKeywordLength)],
          decoration: InputDecoration(
            hintText: isFull ? 'Đã đủ $maxSuggestionIngredients nguyên liệu' : (widget.hintText ?? 'Tìm nguyên liệu…'),
            helperText: isFull ? 'Tối đa $maxSuggestionIngredients nguyên liệu mỗi lần tìm.' : null,
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _isSearching
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
            isDense: true,
          ),
          onChanged: _onQueryChanged,
        ),
        if (_suggestions.isNotEmpty && !isFull)
          Container(
            margin: const EdgeInsets.only(top: AppSpacing.xs),
            constraints: const BoxConstraints(maxHeight: 220),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _suggestions.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final candidate = _suggestions[index];
                return ListTile(
                  dense: true,
                  title: Text(candidate.ingredientName),
                  onTap: () => _pick(candidate),
                );
              },
            ),
          ),
      ],
    );
  }
}
