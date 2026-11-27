import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_badge.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/recipe_draft.dart';
import '../../domain/entities/recipe.dart';
import '../widgets/recipe_editor_widgets.dart';
import 'recipe_step_editor_page.dart';

/// What [CustomerRecipeEditScreen] pops with: the saved recipe, or a
/// deletion. Null when the customer left without saving.
class RecipeEditResult {
  const RecipeEditResult.updated(Recipe this.recipe) : deleted = false;
  const RecipeEditResult.deleted() : recipe = null, deleted = true;

  final Recipe? recipe;
  final bool deleted;
}

/// Editor for the signed-in customer's own PERSONAL recipe (typically one
/// AI video extraction just created). Works on a [RecipeDraft] loaded fresh
/// from `GET /recipes/{id}` and saves with one full-replace `PUT`; every BE
/// rule is checked client-side first (see [RecipeDraft.validate]) and the
/// failing tab is badged, so the customer isn't left decoding a 400/500.
class CustomerRecipeEditScreen extends StatefulWidget {
  const CustomerRecipeEditScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  State<CustomerRecipeEditScreen> createState() => _CustomerRecipeEditScreenState();
}

class _CustomerRecipeEditScreenState extends State<CustomerRecipeEditScreen> with SingleTickerProviderStateMixin {
  final _recipeService = RecipeService();
  late final _tabs = TabController(length: 4, vsync: this);

  RecipeDraft? _draft;
  List<RecipeCategoryOption> _categories = const [];
  String? _loadError;
  bool _saving = false;
  bool _dirty = false;

  /// Only shown after the first save attempt, so a half-done draft isn't
  /// covered in red while the customer is still working on it.
  bool _showErrors = false;

  final _title = TextEditingController();
  final _description = TextEditingController();
  final _prep = TextEditingController();
  final _cook = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _title.dispose();
    _description.dispose();
    _prep.dispose();
    _cook.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final results = await Future.wait([_recipeService.getRecipeDraft(widget.recipeId), _recipeService.getCategories()]);
      if (!mounted) return;
      final draft = results[0] as RecipeDraft;
      _title.text = draft.title;
      _description.text = draft.description;
      _prep.text = '${draft.manualPrepMinutes}';
      _cook.text = '${draft.manualCookMinutes}';
      setState(() {
        _draft = draft;
        _categories = results[1] as List<RecipeCategoryOption>;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = '$e');
    }
  }

  void _edit(VoidCallback change) {
    setState(() {
      change();
      _dirty = true;
    });
  }

  // ---------------------------------------------------------------- catalog

  Future<List<CatalogItem>> _searchIngredients(String query) async {
    final results = await _recipeService.searchIngredients(keyword: query, limit: 20);
    return [for (final r in results) (id: r.ingredientId, name: r.ingredientName)];
  }

  Future<List<CatalogItem>> _searchTools(String query) async {
    final results = await _recipeService.searchTools(keyword: query);
    return [for (final r in results) (id: r.id, name: r.name)];
  }

  Set<String> get _usedIngredientIds => {for (final i in _draft!.ingredients) ?i.ingredientId};
  Set<String> get _usedToolIds => {for (final t in _draft!.tools) ?t.toolId};

  Future<void> _addIngredient() async {
    final picked = await showCatalogPicker(
      context,
      title: 'Thêm nguyên liệu',
      search: _searchIngredients,
      excludeIds: _usedIngredientIds,
    );
    if (picked == null || !mounted) return;
    final ingredient = DraftIngredient.create(ingredientId: picked.id, name: picked.name);
    final edit = await showQuantityDialog(context, title: picked.name, quantity: 0, unit: '');
    if (edit == null) return;
    _edit(() {
      ingredient
        ..quantity = edit.quantity
        ..unit = edit.unit
        ..note = edit.note;
      _draft!.ingredients.add(ingredient);
    });
  }

  Future<void> _mapIngredient(DraftIngredient ingredient) async {
    final picked = await showCatalogPicker(
      context,
      title: ingredient.inCatalog ? 'Đổi nguyên liệu' : 'Chọn nguyên liệu cho "${ingredient.name}"',
      search: _searchIngredients,
      initialQuery: ingredient.inCatalog ? '' : ingredient.name,
      excludeIds: _usedIngredientIds..remove(ingredient.ingredientId),
    );
    if (picked == null) return;
    _edit(() {
      ingredient
        ..ingredientId = picked.id
        ..name = picked.name;
    });
  }

  Future<void> _editIngredient(DraftIngredient ingredient) async {
    final draft = _draft!;
    final edit = await showQuantityDialog(
      context,
      title: ingredient.name,
      quantity: ingredient.quantity,
      unit: ingredient.unit,
      note: ingredient.note,
      helper: draft.steps.isEmpty
          ? null
          : 'Các bước đang dùng tổng ${formatQuantity(draft.stepUsage(ingredient))} ${ingredient.unit}.',
    );
    if (edit == null) return;
    _edit(() {
      ingredient
        ..quantity = edit.quantity
        ..unit = edit.unit
        ..note = edit.note;
    });
  }

  Future<void> _addTool() async {
    final picked = await showCatalogPicker(context, title: 'Thêm dụng cụ', search: _searchTools, excludeIds: _usedToolIds);
    if (picked == null) return;
    _edit(() => _draft!.tools.add(DraftTool.create(toolId: picked.id, name: picked.name)));
  }

  Future<void> _mapTool(DraftTool tool) async {
    final picked = await showCatalogPicker(
      context,
      title: tool.inCatalog ? 'Đổi dụng cụ' : 'Chọn dụng cụ cho "${tool.name}"',
      search: _searchTools,
      initialQuery: tool.inCatalog ? '' : tool.name,
      excludeIds: _usedToolIds..remove(tool.toolId),
    );
    if (picked == null) return;
    _edit(() {
      tool
        ..toolId = picked.id
        ..name = picked.name;
    });
  }

  Future<void> _editTool(DraftTool tool) async {
    final edit = await showQuantityDialog(context, title: tool.name, quantity: tool.quantity, note: tool.note);
    if (edit == null) return;
    _edit(() {
      tool
        ..quantity = edit.quantity
        ..note = edit.note;
    });
  }

  Future<bool> _confirmRemove(String name, {required bool usedInSteps}) async {
    if (!usedInSteps) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Xoá "$name"?'),
        content: const Text('Mục này đang được dùng trong các bước, và cũng sẽ bị bỏ khỏi các bước đó.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Huỷ')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Xoá')),
        ],
      ),
    );
    return ok == true;
  }

  // ------------------------------------------------------------------ steps

  Future<void> _openStep(int? index) async {
    final draft = _draft!;
    final edited = await Navigator.of(context).push<DraftStep>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => RecipeStepEditorPage(
          draft: draft,
          step: index == null ? null : draft.steps[index],
          stepNumber: index == null ? draft.steps.length + 1 : index + 1,
        ),
      ),
    );
    if (edited == null) return;
    _edit(() {
      if (index == null) {
        draft.steps.add(edited);
      } else {
        draft.steps[index] = edited;
      }
    });
  }

  void _moveStep(int index, int delta) {
    final steps = _draft!.steps;
    final target = index + delta;
    if (target < 0 || target >= steps.length) return;
    _edit(() => steps.insert(target, steps.removeAt(index)));
  }

  // ------------------------------------------------------------- save/leave

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || _saving) return;
    draft
      ..title = _title.text
      ..description = _description.text
      ..manualPrepMinutes = int.tryParse(_prep.text) ?? 0
      ..manualCookMinutes = int.tryParse(_cook.text) ?? 0;
    final errors = draft.validate();
    if (errors.isNotEmpty) {
      setState(() => _showErrors = true);
      _tabs.animateTo(RecipeDraftSection.values.indexOf(errors.keys.first));
      _showErrorsSheet(errors);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await _recipeService.updateRecipe(draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu công thức')));
      context.pop(RecipeEditResult.updated(saved));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  void _showErrorsSheet(Map<RecipeDraftSection, List<String>> errors) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.6),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(AppSpacing.base),
              children: [
                Text('Cần sửa trước khi lưu', style: theme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                for (final entry in errors.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: InkWell(
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _tabs.animateTo(RecipeDraftSection.values.indexOf(entry.key));
                      },
                      child: Row(
                        children: [
                          Text(_sectionLabel(entry.key), style: theme.titleSmall),
                          const Icon(Icons.chevron_right, size: 18),
                        ],
                      ),
                    ),
                  ),
                  for (final message in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text('• $message', style: theme.bodySmall),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xoá công thức?'),
        content: const Text('Công thức cá nhân này sẽ bị xoá vĩnh viễn. Điểm đã dùng để tạo sẽ không được hoàn.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Huỷ')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.destructive),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await _recipeService.deleteRecipe(widget.recipeId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã xoá công thức')));
      context.pop(const RecipeEditResult.deleted());
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _confirmDiscard() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bỏ thay đổi?'),
        content: const Text('Các chỉnh sửa chưa lưu sẽ bị mất.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Tiếp tục sửa')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Bỏ thay đổi')),
        ],
      ),
    );
    if (leave == true && mounted) context.pop();
  }

  static String _sectionLabel(RecipeDraftSection section) => switch (section) {
    RecipeDraftSection.info => 'Thông tin',
    RecipeDraftSection.ingredients => 'Nguyên liệu',
    RecipeDraftSection.tools => 'Dụng cụ',
    RecipeDraftSection.steps => 'Các bước',
  };

  // ------------------------------------------------------------------ build

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final errors = draft == null ? const <RecipeDraftSection, List<String>>{} : draft.validate();
    // Unmatched catalog rows are flagged from the start: they're the main
    // reason to open this screen after an AI extraction.
    final unmatchedIngredients = draft?.ingredients.where((i) => !i.inCatalog).length ?? 0;
    final unmatchedTools = draft?.tools.where((t) => !t.inCatalog).length ?? 0;

    Tab tab(RecipeDraftSection section, {int alwaysCount = 0}) {
      final flagged = alwaysCount > 0 || (_showErrors && errors.containsKey(section));
      return Tab(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_sectionLabel(section)),
            if (flagged) ...[
              const SizedBox(width: 4),
              const Icon(Icons.error, size: 14, color: AppColors.destructive),
            ],
          ],
        ),
      );
    }

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sửa công thức'),
          actions: [
            if (draft != null)
              PopupMenuButton<String>(
                enabled: !_saving,
                onSelected: (_) => _delete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Xoá công thức', style: TextStyle(color: AppColors.destructive)),
                  ),
                ],
              ),
          ],
          bottom: draft == null
              ? null
              : TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    tab(RecipeDraftSection.info),
                    tab(RecipeDraftSection.ingredients, alwaysCount: unmatchedIngredients),
                    tab(RecipeDraftSection.tools, alwaysCount: unmatchedTools),
                    tab(RecipeDraftSection.steps),
                  ],
                ),
        ),
        body: draft == null
            ? _buildLoading()
            : TabBarView(
                controller: _tabs,
                children: [
                  _buildInfoTab(draft, errors),
                  _buildIngredientsTab(draft, errors),
                  _buildToolsTab(draft, errors),
                  _buildStepsTab(draft, errors),
                ],
              ),
        bottomNavigationBar: draft == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.sm, AppSpacing.base, AppSpacing.sm),
                  child: AppButton(label: 'Lưu thay đổi', isLoading: _saving, onPressed: _saving ? null : _save),
                ),
              ),
      ),
    );
  }

  Widget _buildLoading() {
    if (_loadError == null) return const Center(child: CircularProgressIndicator());
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_loadError!, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.base),
            AppButton(label: 'Thử lại', onPressed: _load),
          ],
        ),
      ),
    );
  }

  List<Widget> _sectionErrors(Map<RecipeDraftSection, List<String>> errors, RecipeDraftSection section) {
    final messages = errors[section];
    if (!_showErrors || messages == null) return const [];
    return [
      for (final m in messages)
        Padding(padding: const EdgeInsets.only(bottom: AppSpacing.sm), child: EditorNotice(message: m)),
    ];
  }

  Widget _buildInfoTab(RecipeDraft draft, Map<RecipeDraftSection, List<String>> errors) {
    final theme = Theme.of(context).textTheme;
    final categoryIds = {for (final c in _categories) c.id};
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        ..._sectionErrors(errors, RecipeDraftSection.info),
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Tên công thức'),
          onChanged: (v) => _edit(() => draft.title = v),
        ),
        const SizedBox(height: AppSpacing.base),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Mô tả', alignLabelWithHint: true),
          onChanged: (v) => _edit(() => draft.description = v),
        ),
        const SizedBox(height: AppSpacing.base),
        DropdownButtonFormField<String?>(
          initialValue: categoryIds.contains(draft.categoryId) ? draft.categoryId : null,
          isExpanded: true,
          decoration: const InputDecoration(
            labelText: 'Danh mục',
            helperText: 'AI tự đoán danh mục, hãy kiểm tra lại cho đúng.',
          ),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('Chưa chọn')),
            for (final c in _categories) DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
          ],
          onChanged: (v) => _edit(() => draft.categoryId = v),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Độ khó', style: theme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<RecipeDifficulty>(
          segments: [for (final d in RecipeDifficulty.values) ButtonSegment(value: d, label: Text(d.label))],
          selected: {draft.difficulty},
          onSelectionChanged: (s) => _edit(() => draft.difficulty = s.first),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Text('Số phần ăn', style: theme.titleSmall),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: draft.servings > 1 ? () => _edit(() => draft.servings--) : null,
            ),
            Text('${draft.servings}', style: theme.titleMedium),
            IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => _edit(() => draft.servings++)),
          ],
        ),
        const Divider(height: AppSpacing.lg),
        if (draft.steps.isEmpty)
          Row(
            children: [
              Expanded(child: _minutesField(_prep, 'Chuẩn bị (phút)')),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _minutesField(_cook, 'Nấu/Nướng (phút)')),
            ],
          )
        else ...[
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              AppBadge(label: 'Chuẩn bị ${draft.prepMinutes} phút', variant: AppBadgeVariant.secondary, icon: Icons.schedule),
              AppBadge(
                label: 'Nấu/Nướng ${draft.cookMinutes} phút',
                variant: AppBadgeVariant.secondary,
                icon: Icons.local_fire_department_outlined,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Tự tính từ thời lượng các bước. Sửa ở tab "Các bước".',
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          ),
        ],
      ],
    );
  }

  Widget _minutesField(TextEditingController controller, String label) => TextField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label),
    onChanged: (_) => _edit(() {}),
  );

  Widget _buildIngredientsTab(RecipeDraft draft, Map<RecipeDraftSection, List<String>> errors) {
    final unmatched = draft.ingredients.where((i) => !i.inCatalog).length;
    final outOfSync = draft.ingredientsOutOfSync.where((i) => draft.stepUsage(i) > 0).length;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        if (unmatched > 0) ...[
          EditorNotice(
            message:
                '$unmatched nguyên liệu AI nhận diện chưa có trong danh mục. Chọn nguyên liệu tương ứng hoặc xoá để lưu được.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (outOfSync > 0) ...[
          EditorNotice(
            message: '$outOfSync nguyên liệu có lượng khác với tổng lượng dùng ở các bước.',
            actionLabel: 'Cập nhật theo các bước',
            onAction: () => _edit(draft.syncIngredientTotalsFromSteps),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        ..._sectionErrors(errors, RecipeDraftSection.ingredients),
        for (final ingredient in draft.ingredients)
          _CatalogRowCard(
            name: ingredient.name,
            subtitle: [
              '${formatQuantity(ingredient.quantity)} ${ingredient.unit}'.trim(),
              if (ingredient.note != null && ingredient.note!.isNotEmpty) ingredient.note!,
              if (draft.steps.isNotEmpty) 'Các bước dùng ${formatQuantity(draft.stepUsage(ingredient))}',
            ].join(' · '),
            inCatalog: ingredient.inCatalog,
            onTap: () => ingredient.inCatalog ? _editIngredient(ingredient) : _mapIngredient(ingredient),
            onEdit: () => _editIngredient(ingredient),
            onMap: () => _mapIngredient(ingredient),
            onRemove: () async {
              if (await _confirmRemove(ingredient.name, usedInSteps: draft.isUsedInSteps(ingredient.key))) {
                _edit(() => draft.removeIngredient(ingredient));
              }
            },
          ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(onPressed: _addIngredient, icon: const Icon(Icons.add), label: const Text('Thêm nguyên liệu')),
      ],
    );
  }

  Widget _buildToolsTab(RecipeDraft draft, Map<RecipeDraftSection, List<String>> errors) {
    final unmatched = draft.tools.where((t) => !t.inCatalog).length;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        if (unmatched > 0) ...[
          EditorNotice(
            message: '$unmatched dụng cụ AI nhận diện chưa có trong danh mục. Chọn dụng cụ tương ứng hoặc xoá để lưu được.',
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        ..._sectionErrors(errors, RecipeDraftSection.tools),
        for (final tool in draft.tools)
          _CatalogRowCard(
            name: tool.name,
            subtitle: [
              'x${formatQuantity(tool.quantity)}',
              if (tool.note != null && tool.note!.isNotEmpty) tool.note!,
            ].join(' · '),
            inCatalog: tool.inCatalog,
            onTap: () => tool.inCatalog ? _editTool(tool) : _mapTool(tool),
            onEdit: () => _editTool(tool),
            onMap: () => _mapTool(tool),
            onRemove: () async {
              if (await _confirmRemove(tool.name, usedInSteps: draft.isUsedInSteps(tool.key))) {
                _edit(() => draft.removeTool(tool));
              }
            },
          ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(onPressed: _addTool, icon: const Icon(Icons.add), label: const Text('Thêm dụng cụ')),
      ],
    );
  }

  Widget _buildStepsTab(RecipeDraft draft, Map<RecipeDraftSection, List<String>> errors) {
    final theme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.base),
      children: [
        ..._sectionErrors(errors, RecipeDraftSection.steps),
        for (var n = 0; n < draft.steps.length; n++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: AppCard(
              onTap: () => _openStep(n),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bước ${n + 1} · ${draft.steps[n].type.label} · ${draft.steps[n].durationMinutes} phút',
                          style: theme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          draft.steps[n].instruction.isEmpty ? '(Chưa có nội dung)' : draft.steps[n].instruction,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: theme.bodyMedium,
                        ),
                        if (draft.steps[n].ingredients.isNotEmpty || draft.steps[n].tools.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            [
                              for (final i in draft.steps[n].ingredients) ?draft.ingredientByKey(i.refKey)?.name,
                              for (final t in draft.steps[n].tools) ?draft.toolByKey(t.refKey)?.name,
                            ].join(', '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                          ),
                        ],
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (action) {
                      switch (action) {
                        case 'up':
                          _moveStep(n, -1);
                        case 'down':
                          _moveStep(n, 1);
                        case 'delete':
                          _edit(() => draft.steps.removeAt(n));
                      }
                    },
                    itemBuilder: (_) => [
                      if (n > 0) const PopupMenuItem(value: 'up', child: Text('Chuyển lên')),
                      if (n < draft.steps.length - 1) const PopupMenuItem(value: 'down', child: Text('Chuyển xuống')),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Xoá bước', style: TextStyle(color: AppColors.destructive)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(onPressed: () => _openStep(null), icon: const Icon(Icons.add), label: const Text('Thêm bước')),
      ],
    );
  }
}

/// One recipe ingredient/tool row. An unmatched row leads with "Chọn từ
/// danh mục" since it can't be saved as-is.
class _CatalogRowCard extends StatelessWidget {
  const _CatalogRowCard({
    required this.name,
    required this.subtitle,
    required this.inCatalog,
    required this.onTap,
    required this.onEdit,
    required this.onMap,
    required this.onRemove,
  });

  final String name;
  final String subtitle;
  final bool inCatalog;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: theme.titleSmall),
                  if (subtitle.isNotEmpty) Text(subtitle, style: theme.bodySmall),
                  if (!inCatalog) ...[
                    const SizedBox(height: AppSpacing.xs),
                    const AppBadge(label: 'Chưa có trong danh mục', variant: AppBadgeVariant.destructive),
                  ],
                ],
              ),
            ),
            if (!inCatalog) TextButton(onPressed: onMap, child: const Text('Chọn từ danh mục')),
            PopupMenuButton<String>(
              onSelected: (action) {
                switch (action) {
                  case 'edit':
                    onEdit();
                  case 'map':
                    onMap();
                  default:
                    onRemove();
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Sửa lượng/ghi chú')),
                PopupMenuItem(value: 'map', child: Text(inCatalog ? 'Đổi sang mục khác' : 'Chọn từ danh mục')),
                const PopupMenuItem(value: 'remove', child: Text('Xoá', style: TextStyle(color: AppColors.destructive))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
