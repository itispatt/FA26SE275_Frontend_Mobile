import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';
import 'app_button.dart';

/// One section of the filter sheet.
class FilterGroup {
  const FilterGroup({
    required this.key,
    required this.title,
    required this.options,
    this.columns = 3,
    this.defaultValue,
    this.multiple = false,
  }) : assert(!multiple || defaultValue == null);

  final String key;
  final String title;
  final List<({Object value, String label})> options;
  final int columns;

  /// Always-selected fallback (e.g. the default sort order). When null the
  /// group may have nothing selected, and tapping a selected option clears it.
  final Object? defaultValue;

  /// Allows several options; the selected value is then a `Set<Object>`.
  final bool multiple;
}

/// Sheet body height as a share of the screen, the same for every filter sheet
/// however many groups it has.
const _heightFactor = 0.72;

/// Shows the filter sheet. [selected] and the result hold only the values that
/// differ from "no filter" (key = [FilterGroup.key]). Returns null when the
/// sheet is dismissed without pressing "Áp dụng".
Future<Map<String, Object>?> showFilterSheet(
  BuildContext context, {
  required List<FilterGroup> groups,
  required Map<String, Object> selected,
}) {
  return showModalBottomSheet<Map<String, Object>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Root navigator: on a tab's navigator, Android back exits the app.
    useRootNavigator: true,
    useSafeArea: true,
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * _heightFactor,
      child: _FilterSheet(groups: groups, selected: selected),
    ),
  );
}

/// Opens the filter sheet, with a badge counting the active filters.
class FilterButton extends StatelessWidget {
  const FilterButton({super.key, required this.activeCount, required this.onPressed});

  final int activeCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Badge(
      isLabelVisible: activeCount > 0,
      label: Text('$activeCount'),
      // shadcn Badge: small flat pill, not Material's chunky default size.
      smallSize: 16,
      largeSize: 16,
      padding: const EdgeInsets.symmetric(horizontal: 5),
      textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
      backgroundColor: AppColors.primary,
      textColor: AppColors.primaryForeground,
      child: IconButton(
        tooltip: 'Bộ lọc',
        onPressed: onPressed,
        icon: const Icon(Icons.tune, size: 18),
        style: IconButton.styleFrom(
          minimumSize: const Size.square(kMinInteractiveDimension),
          backgroundColor: AppColors.background,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          // flat — no Material tonal elevation on press
          elevation: 0,
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.groups, required this.selected});

  final List<FilterGroup> groups;
  final Map<String, Object> selected;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final Map<String, Object> _selected = {...widget.selected};

  bool _isSelected(FilterGroup group, Object value, Map<String, Object> from) {
    final current = from[group.key] ?? group.defaultValue;
    return group.multiple ? (current as Set<Object>?)?.contains(value) ?? false : current == value;
  }

  void _select(FilterGroup group, Object value) {
    setState(() {
      if (group.multiple) {
        // A new set, so dismissing the sheet leaves the caller's one untouched.
        final values = {...?_selected[group.key] as Set<Object>?};
        if (!values.remove(value)) values.add(value);
        if (values.isEmpty) {
          _selected.remove(group.key);
        } else {
          _selected[group.key] = values;
        }
        return;
      }
      final clears = value == group.defaultValue || (group.defaultValue == null && _selected[group.key] == value);
      if (clears) {
        _selected.remove(group.key);
      } else {
        _selected[group.key] = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text('Bộ lọc', style: theme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final group in widget.groups) ...[
                  Text(group.title, style: theme.titleMedium),
                  if (group.multiple)
                    Text('Chọn được nhiều', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                  const SizedBox(height: AppSpacing.sm),
                  _buildOptions(group),
                  if (group != widget.groups.last) const SizedBox(height: AppSpacing.lg),
                ],
              ],
            ),
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.base),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Đặt lại',
                    variant: AppButtonVariant.outline,
                    size: AppButtonSize.lg,
                    onPressed: () => setState(_selected.clear),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppButton(
                    label: 'Áp dụng',
                    size: AppButtonSize.lg,
                    onPressed: () => Navigator.of(context).pop(_selected),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Groups with more options than this show one sideways-scrolling row.
  static const _maxGridOptions = 6;

  /// Display order per long group, fixed when the sheet opens so a selection
  /// made earlier starts in view and tiles don't jump around while tapping.
  late final Map<String, List<({Object value, String label})>> _rowOptions = {
    for (final group in widget.groups)
      if (group.options.length > _maxGridOptions)
        group.key: [
          ...group.options.where((o) => _isSelected(group, o.value, widget.selected)),
          ...group.options.where((o) => !_isSelected(group, o.value, widget.selected)),
        ],
  };

  Widget _buildTile(FilterGroup group, ({Object value, String label}) option) {
    return _OptionTile(
      label: option.label,
      selected: _isSelected(group, option.value, _selected),
      onTap: () => _select(group, option.value),
    );
  }

  Widget _buildRow(FilterGroup group) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Two and a half tiles: the cut-off one shows the row scrolls.
        final width = (constraints.maxWidth - AppSpacing.sm * 2) / 2.5;
        return SingleChildScrollView(
          key: PageStorageKey(group.key),
          scrollDirection: Axis.horizontal,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.sm,
              children: [
                for (final option in _rowOptions[group.key]!)
                  SizedBox(width: width, child: _buildTile(group, option)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOptions(FilterGroup group) {
    if (_rowOptions.containsKey(group.key)) return _buildRow(group);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Floored so rounding can never push the last tile onto a new row.
        final width = ((constraints.maxWidth - AppSpacing.sm * (group.columns - 1)) / group.columns).floorToDouble();
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in group.options)
              SizedBox(width: width, child: _buildTile(group, option)),
          ],
        );
      },
    );
  }
}

/// Styled like a shadcn/ui `ToggleGroupItem`: flat, hairline border always
/// visible, selected state is a soft primary tint + primary border + primary
/// text — not a solid fill with bold text.
class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.sm);
    final borderColor = selected ? AppColors.primary : AppColors.border;
    // Soft tint instead of a solid container fill — shadcn selected state
    // is "bg-primary/10", not a fully opaque block.
    final background = selected ? AppColors.primary.withValues(alpha: 0.08) : AppColors.background;
    final foreground = selected ? AppColors.primary : AppColors.foreground;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: borderColor)),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: foreground, fontWeight: FontWeight.w500),
            ),
          ),
        ),
      ),
    );
  }
}