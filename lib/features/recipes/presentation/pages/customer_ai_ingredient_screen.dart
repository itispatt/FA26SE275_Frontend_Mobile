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

  Future<void> _submit() async {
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
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text.rich(const TextSpan(text: 'Số lượng bạn có', children: [optionalLabelSuffix]), style: theme.titleSmall),
            Text('Nhập để biết món nào đủ nguyên liệu và còn thiếu bao nhiêu.', style: muted),
            if (_unitsError != null)
              Row(
                children: [
                  Expanded(child: Text(_unitsError!, style: theme.bodySmall?.copyWith(color: AppColors.destructive))),
                  TextButton(onPressed: _loadUnits, child: const Text('Thử lại')),
                ],
              ),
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
                  ? 'Nguyên liệu chưa nhập số lượng được tính là đủ.'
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
                  onTap: () => _openDetail(result.recipe),
                  onBookmarkTap: () => _toggleBookmark(result.recipe),
                  footer: _MatchSummary(match: result.match, sentAmounts: _sentAmounts),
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

/// Ingredient match for one suggested recipe, shown inside its card: count +
/// fulfillment percentage, a progress bar, how many servings the amounts
/// cover, an allergy warning, then each recipe ingredient's status.
class _MatchSummary extends StatelessWidget {
  const _MatchSummary({required this.match, required this.sentAmounts});

  final SuggestedRecipeMatch match;

  /// Whether the search carried any amount (see [_GroupedChecks]).
  final bool sentAmounts;

  /// ≥ 80% → success, ≥ 50% → warning, otherwise neutral.
  Color get _tone {
    if (match.fulfillment >= 0.8) return AppColors.success;
    if (match.fulfillment >= 0.5) return AppColors.warning;
    return AppColors.mutedForeground;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final percent = (match.fulfillment * 100).round();
    final possibleServings = match.possibleServings;
    final allergyNames = match.myAllergenWarnings.map((a) => a.name).join(', ');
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
          label: 'Đáp ứng $percent phần trăm',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: match.fulfillment.clamp(0.0, 1.0),
              minHeight: 6,
              color: _tone,
              backgroundColor: AppColors.muted,
            ),
          ),
        ),
        // Null when nothing could be compared or something is missing — then
        // hidden rather than shown as 0.
        if (possibleServings != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Icon(Icons.people_outline, size: 16, color: AppColors.primary),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Làm được khoảng ${formatQuantity(possibleServings, decimals: 2)} phần ăn',
                  style: theme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
        // Suggestions never hide recipes with the customer's allergens, so warn loudly.
        if (allergyNames.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          StatusToneBadge(
            label: 'Có chất bạn dị ứng: $allergyNames',
            icon: Icons.warning_amber_rounded,
            tone: StatusTone.danger,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (match.ingredients.isNotEmpty)
          _GroupedChecks(checks: match.ingredients, sentAmounts: sentAmounts)
        else
          _LegacyChips(match: match),
      ],
    );
  }
}

/// "Còn thiếu" (missing, then not enough — each with the amount to buy)
/// above "Đã có" as chips. An unknown-amount chip gets a "?" only when the
/// customer typed amounts: without any, every owned ingredient is unknown
/// and the mark would just be noise.
class _GroupedChecks extends StatelessWidget {
  const _GroupedChecks({required this.checks, required this.sentAmounts});

  final List<IngredientCheck> checks;
  final bool sentAmounts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final groupTitle = theme.labelMedium?.copyWith(color: AppColors.mutedForeground, fontWeight: FontWeight.w600);
    final short = [
      ...checks.where((c) => c.status == IngredientCheckStatus.missing),
      ...checks.where((c) => c.status == IngredientCheckStatus.notEnough),
    ];
    final have = checks
        .where((c) => c.status == IngredientCheckStatus.enough || c.status == IngredientCheckStatus.unknownQuantity)
        .toList();
    bool isUnknown(IngredientCheck c) => sentAmounts && c.status == IngredientCheckStatus.unknownQuantity;
    final anyUnknown = have.any(isUnknown);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (short.isEmpty)
          Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: AppColors.success),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  anyUnknown || !sentAmounts ? 'Đã có đủ các loại nguyên liệu' : 'Đã đủ nguyên liệu!',
                  style: theme.bodySmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          )
        else ...[
          Text('Còn thiếu (${short.length})', style: groupTitle),
          const SizedBox(height: AppSpacing.xs),
          for (final check in short) _ShortRow(check: check),
        ],
        if (have.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Đã có (${have.length})', style: groupTitle),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final check in have)
                _IngredientChip(
                  label: isUnknown(check) && check.requiredQuantity != null
                      ? '${check.ingredientName} · cần ${formatAmount(check.requiredQuantity!, check.unitName)}'
                      : check.ingredientName,
                  have: true,
                  unknownAmount: isUnknown(check),
                ),
            ],
          ),
          if (anyUnknown) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('? = chưa so được lượng (chưa nhập hoặc khác loại đơn vị)', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          ],
        ],
      ],
    );
  }
}

/// A missing or short ingredient: icon, name, and the amount still needed
/// right-aligned (short enough to stay on one line).
class _ShortRow extends StatelessWidget {
  const _ShortRow({required this.check});

  final IngredientCheck check;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final missing = check.status == IngredientCheckStatus.missing;
    final color = missing ? AppColors.destructive : AppColors.warning;
    final amount = missing ? check.requiredQuantity : check.shortageQuantity;
    final label = amount == null
        ? (missing ? 'chưa có' : 'chưa đủ')
        : '${missing ? 'cần' : 'thiếu'} ${formatAmount(amount, check.unitName)}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(missing ? Icons.cancel_outlined : Icons.error_outline, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(check.ingredientName, style: theme.bodySmall)),
          const SizedBox(width: AppSpacing.sm),
          Text(label, style: theme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Have / missing name chips, for a BE that doesn't send `ingredients` yet.
class _LegacyChips extends StatelessWidget {
  const _LegacyChips({required this.match});

  final SuggestedRecipeMatch match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (match.matchedIngredients.isNotEmpty) ...[
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [for (final name in match.matchedIngredients) _IngredientChip(label: name, have: true)],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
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
/// two lists read as a matching pair. [unknownAmount] → neutral with a "?".
class _IngredientChip extends StatelessWidget {
  const _IngredientChip({required this.label, required this.have, this.unknownAmount = false});

  final String label;
  final bool have;
  final bool unknownAmount;

  @override
  Widget build(BuildContext context) {
    final color = unknownAmount
        ? AppColors.mutedForeground
        : have
        ? AppColors.success
        : AppColors.destructive;
    final icon = unknownAmount
        ? Icons.help_outline
        : have
        ? Icons.check
        : Icons.close;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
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
