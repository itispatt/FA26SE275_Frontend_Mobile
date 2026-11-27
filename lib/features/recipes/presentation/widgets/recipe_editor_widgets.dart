import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/models/recipe_draft.dart';

/// A catalog row picked from [showCatalogPicker].
typedef CatalogItem = ({String id, String name});

/// Bottom sheet that searches a catalog (ingredients or tools) as the
/// customer types. [initialQuery] pre-fills the search — e.g. the AI's raw
/// name for an unmatched row, so the likely match is already listed.
Future<CatalogItem?> showCatalogPicker(
  BuildContext context, {
  required String title,
  required Future<List<CatalogItem>> Function(String query) search,
  String initialQuery = '',
  Set<String> excludeIds = const {},
}) {
  return showModalBottomSheet<CatalogItem>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CatalogPickerSheet(title: title, search: search, initialQuery: initialQuery, excludeIds: excludeIds),
  );
}

class _CatalogPickerSheet extends StatefulWidget {
  const _CatalogPickerSheet({
    required this.title,
    required this.search,
    required this.initialQuery,
    required this.excludeIds,
  });

  final String title;
  final Future<List<CatalogItem>> Function(String query) search;
  final String initialQuery;
  final Set<String> excludeIds;

  @override
  State<_CatalogPickerSheet> createState() => _CatalogPickerSheetState();
}

class _CatalogPickerSheetState extends State<_CatalogPickerSheet> {
  late final _query = TextEditingController(text: widget.initialQuery);
  Timer? _debounce;
  int _seq = 0;
  List<CatalogItem> _results = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _run);
  }

  Future<void> _run() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await widget.search(_query.text);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.base, AppSpacing.base, AppSpacing.sm),
              child: Text(widget.title, style: theme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              child: TextField(
                controller: _query,
                autofocus: widget.initialQuery.isEmpty,
                onChanged: _onChanged,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _run(),
                decoration: const InputDecoration(hintText: 'Tìm trong danh mục', prefixIcon: Icon(Icons.search)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(child: _buildResults(theme)),
          ],
        ),
      ),
    );
  }

  Widget _buildResults(TextTheme theme) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text(_error!, textAlign: TextAlign.center));
    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'Không tìm thấy trong danh mục. Thử từ khoá khác, ngắn hơn.',
            style: theme.bodyMedium?.copyWith(color: AppColors.mutedForeground),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final item = _results[index];
        final taken = widget.excludeIds.contains(item.id);
        return ListTile(
          title: Text(item.name),
          subtitle: taken ? const Text('Đã có trong công thức') : null,
          enabled: !taken,
          trailing: taken ? null : const Icon(Icons.add),
          onTap: taken ? null : () => Navigator.of(context).pop(item),
        );
      },
    );
  }
}

/// Parses a customer-typed quantity, accepting `,` as decimal separator.
double? parseQuantity(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

final quantityInputFormatters = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

/// Result of [showQuantityDialog].
typedef QuantityEdit = ({double quantity, String unit, String? note});

/// Quantity (+ optional unit, + note) editor for one recipe ingredient/tool.
/// [unit] null hides the unit field (tools have none).
Future<QuantityEdit?> showQuantityDialog(
  BuildContext context, {
  required String title,
  required double quantity,
  String? unit,
  String? note,
  String? helper,
}) {
  return showDialog<QuantityEdit>(
    context: context,
    builder: (_) => _QuantityDialog(title: title, quantity: quantity, unit: unit, note: note, helper: helper),
  );
}

class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog({required this.title, required this.quantity, this.unit, this.note, this.helper});

  final String title;
  final double quantity;
  final String? unit;
  final String? note;
  final String? helper;

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  late final _qty = TextEditingController(text: widget.quantity > 0 ? formatQuantity(widget.quantity) : '');
  late final _unit = TextEditingController(text: widget.unit ?? '');
  late final _note = TextEditingController(text: widget.note ?? '');
  String? _error;

  @override
  void dispose() {
    _qty.dispose();
    _unit.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    final q = parseQuantity(_qty.text);
    if (q == null || q <= 0) {
      setState(() => _error = 'Nhập lượng lớn hơn 0');
      return;
    }
    if (widget.unit != null && _unit.text.trim().isEmpty) {
      setState(() => _error = 'Nhập đơn vị (g, ml, quả…)');
      return;
    }
    final note = _note.text.trim();
    Navigator.of(context).pop((quantity: q, unit: _unit.text.trim(), note: note.isEmpty ? null : note));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _qty,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: quantityInputFormatters,
                    decoration: InputDecoration(labelText: widget.unit == null ? 'Số lượng' : 'Lượng'),
                  ),
                ),
                if (widget.unit != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextField(controller: _unit, decoration: const InputDecoration(labelText: 'Đơn vị')),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'Ghi chú (tuỳ chọn)')),
            if (widget.helper != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(widget.helper!, style: Theme.of(context).textTheme.bodySmall),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_error!, style: const TextStyle(color: AppColors.destructive)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Huỷ')),
        FilledButton(onPressed: _submit, child: const Text('Xong')),
      ],
    );
  }
}

/// Inline warning banner used across the editor's tabs.
class EditorNotice extends StatelessWidget {
  const EditorNotice({super.key, required this.message, this.actionLabel, this.onAction, this.isError = true});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.destructive : AppColors.mutedForeground;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isError ? AppColors.destructive.withValues(alpha: 0.06) : AppColors.muted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(isError ? Icons.warning_amber_rounded : Icons.info_outline, color: color, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
          if (actionLabel != null) TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}
