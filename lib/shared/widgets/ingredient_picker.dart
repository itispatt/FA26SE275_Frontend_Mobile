import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/api/recipe_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import '../../features/recipes/data/models/recipe_suggestion_models.dart';

/// Chip list of chosen [SelectedIngredient]s + a search box that autocompletes
/// against `GET /recipe-suggestions/ingredients` (debounced), for screens
/// that need real catalog ingredient ids rather than free-text tags.
class IngredientPicker extends StatefulWidget {
  const IngredientPicker({super.key, required this.selected, required this.onChanged, this.hintText});

  final List<SelectedIngredient> selected;
  final ValueChanged<List<SelectedIngredient>> onChanged;
  final String? hintText;

  @override
  State<IngredientPicker> createState() => _IngredientPickerState();
}

class _IngredientPickerState extends State<IngredientPicker> {
  final _recipeService = RecipeService();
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
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(query));
  }

  Future<void> _search(String query) async {
    setState(() => _isSearching = true);
    try {
      final results = await _recipeService.searchIngredients(keyword: query);
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _suggestions = results;
      });
    } catch (_) {
      if (!mounted) return;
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
    if (widget.selected.contains(ingredient)) return;
    widget.onChanged([...widget.selected, ingredient]);
    _controller.clear();
    setState(() => _suggestions = const []);
  }

  void _remove(SelectedIngredient ingredient) {
    widget.onChanged(widget.selected.where((i) => i != ingredient).toList());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.selected.isNotEmpty)
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final ingredient in widget.selected)
                Chip(
                  label: Text(ingredient.name),
                  onDeleted: () => _remove(ingredient),
                  backgroundColor: AppColors.muted,
                  deleteIconColor: AppColors.mutedForeground,
                ),
            ],
          ),
        if (widget.selected.isNotEmpty) const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: widget.hintText ?? 'Tìm nguyên liệu…',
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
        if (_suggestions.isNotEmpty)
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
