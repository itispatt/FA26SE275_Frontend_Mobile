import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/quantity_utils.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_input.dart';
import '../../../../shared/widgets/ingredient_picker.dart';
import '../../../../shared/widgets/recipe_card.dart';
import '../../../../shared/widgets/state_message.dart';
import '../../../../shared/widgets/status_tone_badge.dart';
import '../../../../core/api/profile_service.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../profile/domain/entities/customer_profile.dart' show DietPreference;
import '../../data/models/recipe_suggestion_models.dart';
import '../../domain/entities/recipe.dart';
import '../widgets/recipe_match_summary.dart';
import 'customer_recipe_detail_screen.dart' show FullRecipeDetail;
import '../../../../core/network/api_error_messages.dart';

/// BE `IngredientAmount.quantity` upper bound.
const _maxQuantity = 100000;

/// `GET /recipe-suggestions/ingredients` (manual pick, via [IngredientPicker])
/// + `/images/recognize` (via [RoutePaths.customerAiCamera]) both feed the
/// same `_selected` list, each entry optionally with the amount the customer
/// has. [_submit] sends it to `POST /recipe-suggestions`, which ranks recipes
/// by how much of each ingredient is covered (`fulfillment`), then by how
/// many ingredient types are (`coverage`).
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
  late List<SelectedIngredient> _selected = SelectedIngredient.merge(const [], widget.initialSelected ?? const []);
  List<_RecipeMatch>? _results;
  bool _isSearching = false;
  String? _error;

  /// Amount text per ingredient id; the unit lives on the [SelectedIngredient].
  final Map<String, TextEditingController> _quantityControllers = {};

  List<MeasurementUnitOption> _units = const [];
  String? _unitsError;

  /// Row errors only show after a submit attempt.
  bool _showAmountErrors = false;

  /// Whether the last search sent any amount, which changes how results read.
  bool _sentAmounts = false;

  /// What the last search sent, by ingredient id (its `selectedIngredients`),
  /// so each result row can say why an amount couldn't be compared.
  Map<String, SelectedIngredient> _yourIngredients = const {};

  /// Allergy warnings per ingredient id, as returned by the last search.
  Map<String, List<Allergen>> _allergyWarnings = const {};

  /// Null until the saved diet is known (or the customer touches the switch);
  /// sent as null, the backend follows the saved diet by itself.
  bool? _vegetarianOnly;

  /// Whether [_results] came from a vegetarian-only search.
  bool _resultsVegetarianOnly = false;

  /// Non-vegetarian ingredients in the selection, as of the last search.
  Set<String> _nonVegetarianIds = const {};

  @override
  void initState() {
    super.initState();
    _loadUnits();
    _loadDiet();
  }

  /// Only sets where the switch starts. If it fails, the first search still
  /// uses the saved diet and reports back which mode it applied.
  Future<void> _loadDiet() async {
    try {
      final diet = await ProfileService().getDietPreference();
      if (!mounted || _vegetarianOnly != null) return;
      setState(() => _vegetarianOnly = diet == DietPreference.lactoOvoVegetarian);
    } catch (_) {}
  }

  void _searchAllRecipes() {
    setState(() => _vegetarianOnly = false);
    _submit();
  }

  @override
  void dispose() {
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadUnits() async {
    setState(() => _unitsError = null);
    try {
      final units = await _recipeService.getUnits();
      if (!mounted) return;
      setState(() => _units = units);
    } catch (e) {
      if (!mounted) return;
      setState(() => _unitsError = displayErrorMessage(e, fallback: 'Không tải được danh sách đơn vị.'));
    }
  }

  TextEditingController _controllerFor(SelectedIngredient ingredient) {
    return _quantityControllers.putIfAbsent(
      ingredient.id,
      () => TextEditingController(text: ingredient.quantity == null ? '' : formatQuantity(ingredient.quantity!)),
    );
  }

  /// Replaces the selection, dropping the amount fields of removed ingredients
  /// and filling empty ones that a photo just brought an amount for.
  void _setSelected(List<SelectedIngredient> next) {
    final ids = next.map((i) => i.id).toSet();
    _quantityControllers.removeWhere((id, controller) {
      if (ids.contains(id)) return false;
      controller.dispose();
      return true;
    });
    for (final ingredient in next) {
      final controller = _quantityControllers[ingredient.id];
      if (controller != null && controller.text.trim().isEmpty && ingredient.quantity != null) {
        controller.text = formatQuantity(ingredient.quantity!);
      }
    }
    setState(() => _selected = next);
  }

  void _setUnit(SelectedIngredient ingredient, String? unitId) {
    final unitName = unitId == null ? null : _unitName(unitId) ?? ingredient.unitName;
    _setSelected([
      for (final i in _selected)
        i.id == ingredient.id ? i.withAmount(quantity: i.quantity, unitId: unitId, unitName: unitName) : i,
    ]);
  }

  String? _unitName(String unitId) {
    for (final unit in _units) {
      if (unit.id == unitId) return unit.name;
    }
    return null;
  }

  /// Both blank is fine (no amount); otherwise a number in (0, 100000] and a unit.
  String? _amountError(SelectedIngredient ingredient) {
    final text = _controllerFor(ingredient).text.trim();
    if (text.isEmpty && ingredient.unitId == null) return null;
    if (text.isEmpty) return 'Nhập số lượng hoặc bỏ chọn đơn vị.';
    final quantity = parseQuantity(text);
    if (quantity == null) return 'Số lượng không hợp lệ.';
    if (quantity <= 0) return 'Số lượng phải lớn hơn 0.';
    if (quantity > _maxQuantity) return 'Số lượng tối đa là $_maxQuantity.';
    if (ingredient.unitId == null) return 'Chọn đơn vị cho số lượng này.';
    return null;
  }

  /// [_selected] with each typed amount applied; amounts with an error are
  /// dropped (only called once every row is valid).
  List<SelectedIngredient> _withTypedAmounts() {
    return [
      for (final i in _selected)
        if (_amountError(i) == null && parseQuantity(_controllerFor(i).text) != null)
          i.withAmount(quantity: parseQuantity(_controllerFor(i).text), unitId: i.unitId, unitName: i.unitName)
        else
          i.withAmount(quantity: null, unitId: null, unitName: null),
    ];
  }

  /// A photo merged into a manual list can go past the cap the picker keeps.
  bool get _tooMany => _selected.length > maxSuggestionIngredients;

  Future<void> _submit() async {
    if (_tooMany) return;
    if (_selected.any((i) => _amountError(i) != null)) {
      setState(() {
        _showAmountErrors = true;
        _error = 'Kiểm tra lại số lượng: nhập cả số và đơn vị, hoặc để trống cả hai.';
      });
      return;
    }
    final ingredients = _withTypedAmounts();
    setState(() {
      _isSearching = true;
      _error = null;
      _showAmountErrors = false;
    });
    try {
      final suggestion = await _recipeService.suggestRecipes(ingredients, vegetarianOnly: _vegetarianOnly);
      if (!mounted) return;
      // Set before loading the recipes, so the warnings show even if that fails.
      setState(() {
        _allergyWarnings = suggestion.selectedAllergyWarnings;
        _nonVegetarianIds = suggestion.nonVegetarianIngredientIds;
        _vegetarianOnly = suggestion.vegetarianOnly;
      });
      final recipes = await Future.wait(suggestion.recipes.map((m) => _recipeService.getById(m.recipeId)));
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _sentAmounts = ingredients.any((i) => i.hasAmount);
        _yourIngredients = {for (final i in suggestion.selectedIngredients) i.id: i};
        _resultsVegetarianOnly = suggestion.vegetarianOnly;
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
  Future<void> _openDetail(_RecipeMatch result) async {
    // Already the full `GET /recipes/{id}` payload — don't refetch. The match
    // goes along, so the detail shows the same have/missing breakdown.
    await context.push(
      RoutePaths.customerRecipeDetail,
      extra: FullRecipeDetail(result.recipe, match: result.match, yourIngredients: _yourIngredients),
    );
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

  /// `POST /recipe-suggestions` only fails with 400 in practice (an
  /// invalid/removed ingredient id, or an amount the BE rejects), so this
  /// surfaces the message with a way forward — back to the selection.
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
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    return Scaffold(
      appBar: AppBar(title: const Text('Mình có thể làm món gì?')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          Text('Thêm các nguyên liệu bạn có', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          IngredientPicker(selected: _selected, onChanged: _setSelected),
          if (_tooMany) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Tối đa $maxSuggestionIngredients nguyên liệu mỗi lần tìm, hãy bỏ bớt ${_selected.length - maxSuggestionIngredients}.',
              style: theme.bodySmall?.copyWith(color: AppColors.destructive),
            ),
          ],
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text.rich(const TextSpan(text: 'Số lượng bạn có', children: [optionalLabelSuffix]), style: theme.titleSmall),
            Text('Nhập để biết món nào đủ nguyên liệu và còn thiếu bao nhiêu.', style: muted),
            if (_unitsError != null) InlineErrorMessage(message: _unitsError!, onRetry: _loadUnits),
            const SizedBox(height: AppSpacing.xs),
            for (final ingredient in _selected)
              _AmountRow(
                key: ValueKey(ingredient.id),
                ingredient: ingredient,
                controller: _controllerFor(ingredient),
                units: _units,
                allergens: _allergyWarnings[ingredient.id] ?? const [],
                notVegetarian: (_vegetarianOnly ?? false) && _nonVegetarianIds.contains(ingredient.id),
                enabled: !_isSearching,
                errorText: _showAmountErrors ? _amountError(ingredient) : null,
                onChanged: () {
                  if (_showAmountErrors) setState(() {});
                },
                onUnitChanged: (unitId) => _setUnit(ingredient, unitId),
              ),
          ],
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Chỉ món chay', style: theme.titleSmall),
            subtitle: Text('Có trứng, sữa. Chỉ tính món đã có đủ thông tin nguyên liệu.', style: muted),
            value: _vegetarianOnly ?? false,
            onChanged: _isSearching ? null : (value) => setState(() => _vegetarianOnly = value),
          ),
          const SizedBox(height: AppSpacing.sm),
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
                      _setSelected(SelectedIngredient.merge(_selected, detected));
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: AppButton(
                  label: _isSearching ? 'Đang tìm…' : 'Tìm công thức',
                  isLoading: _isSearching,
                  onPressed: (_isSearching || _selected.isEmpty || _tooMany) ? null : _submit,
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
          // the ones the BE sends are covered by this empty state and the
          // notes below.
          if (_results != null && _results!.isEmpty)
            _resultsVegetarianOnly
                ? StateMessage(
                    icon: Icons.search_off,
                    message: 'Chưa có món chay nào phù hợp với nguyên liệu bạn chọn.',
                    actionLabel: 'Tìm cả món không chay',
                    onAction: _isSearching || _selected.isEmpty ? null : _searchAllRecipes,
                  )
                : const StateMessage(
                    icon: Icons.search_off,
                    message: 'Chưa có công thức nào phù hợp với nguyên liệu bạn chọn.',
                  ),
          if (_results != null && _results!.isNotEmpty) ...[
            Text('Công thức phù hợp (${_results!.length})', style: theme.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _sentAmounts
                  ? 'Nguyên liệu chưa nhập số lượng được tính là đủ. Đơn vị không so được với công thức (vd g và ml) được tính một nửa.'
                  : 'Tỷ lệ khớp chỉ tính theo loại nguyên liệu, chưa kiểm tra số lượng.',
              style: muted,
            ),
            const SizedBox(height: AppSpacing.sm),
            // BE order (fulfillment, then coverage) — not re-sorted here.
            for (final result in _results!)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: RecipeCard(
                  recipe: result.recipe,
                  onTap: () => _openDetail(result),
                  onBookmarkTap: () => _toggleBookmark(result.recipe),
                  footer: RecipeMatchSummary(match: result.match, yourIngredients: _yourIngredients),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// One selected ingredient's optional amount: number + unit, with the raw
/// photo words as a hint when the AI read a unit the catalog doesn't have.
class _AmountRow extends StatelessWidget {
  const _AmountRow({
    super.key,
    required this.ingredient,
    required this.controller,
    required this.units,
    required this.allergens,
    required this.notVegetarian,
    required this.enabled,
    required this.errorText,
    required this.onChanged,
    required this.onUnitChanged,
  });

  final SelectedIngredient ingredient;
  final TextEditingController controller;
  final List<MeasurementUnitOption> units;
  final List<Allergen> allergens;

  /// Vegetarian-only is on and no such recipe can use this ingredient.
  final bool notVegetarian;
  final bool enabled;
  final String? errorText;
  final VoidCallback onChanged;
  final ValueChanged<String?> onUnitChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final unitId = ingredient.unitId;
    // A unit from the photo may be missing from the list (it failed to load).
    final options = [
      ...units,
      if (unitId != null && !units.any((u) => u.id == unitId))
        MeasurementUnitOption(id: unitId, name: ingredient.unitName ?? 'Đơn vị'),
    ];
    final hint = ingredient.quantityHint;
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md));
    // Tighter than the theme's, so the placeholder fits in full.
    const fieldPadding = EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.sm + 2);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ingredient.name, style: theme.bodyMedium),
                    if (hint != null && unitId == null)
                      Text('Ảnh ghi: $hint', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: controller,
                  enabled: enabled,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textAlign: TextAlign.end,
                  style: theme.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Số lượng',
                    isDense: true,
                    contentPadding: fieldPadding,
                    border: border,
                    errorText: errorText == null ? null : '',
                    errorStyle: const TextStyle(height: 0, fontSize: 0),
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              SizedBox(
                width: 124,
                child: DropdownButtonFormField<String?>(
                  initialValue: unitId,
                  key: ValueKey('${ingredient.id}-$unitId-${options.length}'),
                  isExpanded: true,
                  style: theme.bodyMedium,
                  iconSize: 20,
                  decoration: InputDecoration(
                    isDense: true,
                    border: border,
                    // The dropdown's content is 4dp taller than the text field's.
                    contentPadding: const EdgeInsets.all(AppSpacing.sm),
                  ),
                  // Closed field: no unit reads as a placeholder, not as "Không chọn".
                  selectedItemBuilder: (context) => [
                    Text('Đơn vị', style: Theme.of(context).inputDecorationTheme.hintStyle),
                    for (final unit in options) Text(unit.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Không chọn')),
                    for (final unit in options)
                      DropdownMenuItem<String?>(value: unit.id, child: Text(unit.name, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: enabled ? onUnitChanged : null,
                ),
              ),
            ],
          ),
          if (allergens.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            StatusToneBadge(
              label: 'Bạn dị ứng: ${allergens.map((a) => a.name).join(', ')}',
              icon: Icons.warning_amber_rounded,
              tone: StatusTone.danger,
            ),
          ],
          if (notVegetarian) ...[
            const SizedBox(height: AppSpacing.xs),
            const StatusToneBadge(
              label: 'Nguyên liệu không chay',
              icon: Icons.info_outline,
              tone: StatusTone.warning,
            ),
          ],
          if (errorText != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(errorText!, style: theme.bodySmall?.copyWith(color: AppColors.destructive)),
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
