import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/models/recipe_draft.dart';
import '../widgets/recipe_editor_widgets.dart';

/// Edits one [DraftStep] on a working copy; pops with the edited copy on
/// "Xong", or null when cancelled. [draft] is read-only here — it supplies
/// the recipe-level ingredients/tools a step may use, and how much of each
/// the *other* steps already use (for the "còn lại" hint).
class RecipeStepEditorPage extends StatefulWidget {
  const RecipeStepEditorPage({super.key, required this.draft, required this.step, required this.stepNumber});

  final RecipeDraft draft;

  /// Null for a new step.
  final DraftStep? step;
  final int stepNumber;

  @override
  State<RecipeStepEditorPage> createState() => _RecipeStepEditorPageState();
}

class _RecipeStepEditorPageState extends State<RecipeStepEditorPage> {
  late final DraftStep _step =
      widget.step?.copy() ?? DraftStep(instruction: '', durationMinutes: 0, type: DraftStepType.preparation);
  late final _instruction = TextEditingController(text: _step.instruction);
  late final _duration = TextEditingController(text: '${_step.durationMinutes}');
  late final _notes = TextEditingController(text: _step.notes ?? '');
  final _qtyControllers = <String, TextEditingController>{};
  String? _error;

  @override
  void dispose() {
    _instruction.dispose();
    _duration.dispose();
    _notes.dispose();
    for (final c in _qtyControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _qtyController(String id, double quantity) =>
      _qtyControllers.putIfAbsent(id, () => TextEditingController(text: formatQuantity(quantity)));

  /// How much of [ingredient] the steps other than this one use.
  double _usedElsewhere(DraftIngredient ingredient) {
    final original = widget.step;
    var used = widget.draft.stepUsage(ingredient);
    if (original != null) {
      used -= original.ingredients.where((i) => i.refKey == ingredient.key).fold(0.0, (a, i) => a + i.quantity);
    }
    return used;
  }

  void _addIngredient(DraftIngredient ingredient) {
    final remaining = ingredient.quantity - _usedElsewhere(ingredient);
    setState(() => _step.ingredients.add(DraftStepItem(refKey: ingredient.key, quantity: remaining > 0 ? remaining : 0)));
  }

  void _addTool(DraftTool tool) {
    setState(() => _step.tools.add(DraftStepItem(refKey: tool.key, quantity: tool.quantity)));
  }

  void _done() {
    if (_instruction.text.trim().isEmpty) {
      setState(() => _error = 'Nhập nội dung cho bước này.');
      return;
    }
    final duration = int.tryParse(_duration.text.trim()) ?? 0;
    for (final item in [..._step.ingredients, ..._step.tools]) {
      final q = parseQuantity(_qtyControllers[item.refKey]?.text ?? formatQuantity(item.quantity));
      if (q == null || q <= 0) {
        setState(() => _error = 'Mỗi nguyên liệu/dụng cụ trong bước cần lượng lớn hơn 0.');
        return;
      }
      item.quantity = q;
    }
    _step
      ..instruction = _instruction.text.trim()
      ..durationMinutes = duration < 0 ? 0 : duration
      ..notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    Navigator.of(context).pop(_step);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final draft = widget.draft;
    final usedIngredientKeys = {for (final i in _step.ingredients) i.refKey};
    final usedToolKeys = {for (final t in _step.tools) t.refKey};
    final addableIngredients = draft.ingredients.where((i) => !usedIngredientKeys.contains(i.key)).toList();
    final addableTools = draft.tools.where((t) => !usedToolKeys.contains(t.key)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.step == null ? 'Thêm bước ${widget.stepNumber}' : 'Sửa bước ${widget.stepNumber}'),
        actions: [TextButton(onPressed: _done, child: const Text('Xong'))],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.base),
        children: [
          TextField(
            controller: _instruction,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nội dung bước', alignLabelWithHint: true),
          ),
          const SizedBox(height: AppSpacing.base),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<DraftStepType>(
                  segments: [
                    for (final t in DraftStepType.values) ButtonSegment(value: t, label: Text(t.label)),
                  ],
                  selected: {_step.type},
                  onSelectionChanged: (s) => setState(() => _step.type = s.first),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _duration,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Phút'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Thời gian chuẩn bị/nấu của công thức được tính tự động từ tổng thời lượng các bước.',
            style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          ),
          const SizedBox(height: AppSpacing.base),
          TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Mẹo/ghi chú (tuỳ chọn)')),
          const Divider(height: AppSpacing.xl),
          Text('Nguyên liệu dùng ở bước này', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final item in _step.ingredients)
            if (draft.ingredientByKey(item.refKey) case final ingredient?)
              _ItemRow(
                name: ingredient.name,
                unit: ingredient.unit,
                controller: _qtyController(item.refKey, item.quantity),
                helper:
                    'Công thức: ${formatQuantity(ingredient.quantity)} ${ingredient.unit} · bước khác dùng ${formatQuantity(_usedElsewhere(ingredient))}',
                onRemove: () => setState(() {
                  _step.ingredients.remove(item);
                  _qtyControllers.remove(item.refKey)?.dispose();
                }),
              ),
          _AddMenu<DraftIngredient>(
            label: 'Thêm nguyên liệu vào bước',
            items: addableIngredients,
            nameOf: (i) => i.name,
            emptyHint: draft.ingredients.isEmpty
                ? 'Thêm nguyên liệu ở tab "Nguyên liệu" trước.'
                : 'Đã dùng hết nguyên liệu của công thức.',
            onSelected: _addIngredient,
          ),
          const Divider(height: AppSpacing.xl),
          Text('Dụng cụ dùng ở bước này', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final item in _step.tools)
            if (draft.toolByKey(item.refKey) case final tool?)
              _ItemRow(
                name: tool.name,
                unit: '',
                controller: _qtyController(item.refKey, item.quantity),
                helper: 'Tối đa ${formatQuantity(tool.quantity)}',
                onRemove: () => setState(() {
                  _step.tools.remove(item);
                  _qtyControllers.remove(item.refKey)?.dispose();
                }),
              ),
          _AddMenu<DraftTool>(
            label: 'Thêm dụng cụ vào bước',
            items: addableTools,
            nameOf: (t) => t.name,
            emptyHint: draft.tools.isEmpty ? 'Thêm dụng cụ ở tab "Dụng cụ" trước.' : 'Đã dùng hết dụng cụ của công thức.',
            onSelected: _addTool,
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.base),
            Text(_error!, style: const TextStyle(color: AppColors.destructive)),
          ],
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.name,
    required this.unit,
    required this.controller,
    required this.helper,
    required this.onRemove,
  });

  final String name;
  final String unit;
  final TextEditingController controller;
  final String helper;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: theme.bodyMedium),
                Text(helper, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
              ],
            ),
          ),
          SizedBox(
            width: 88,
            child: TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: quantityInputFormatters,
              textAlign: TextAlign.end,
              decoration: InputDecoration(isDense: true, suffixText: unit.isEmpty ? null : unit),
            ),
          ),
          IconButton(icon: const Icon(Icons.close), tooltip: 'Bỏ khỏi bước', onPressed: onRemove),
        ],
      ),
    );
  }
}

class _AddMenu<T> extends StatelessWidget {
  const _AddMenu({
    required this.label,
    required this.items,
    required this.nameOf,
    required this.emptyHint,
    required this.onSelected,
  });

  final String label;
  final List<T> items;
  final String Function(T) nameOf;
  final String emptyHint;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(emptyHint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.mutedForeground));
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: PopupMenuButton<T>(
        onSelected: onSelected,
        itemBuilder: (_) => [for (final item in items) PopupMenuItem(value: item, child: Text(nameOf(item)))],
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpacing.xs),
              Text(label, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
