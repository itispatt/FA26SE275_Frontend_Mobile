import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

enum _AppChipKind { choice, filter, action, removable, info }

/// The one chip used across the app, styled to read like shadcn/ui's
/// Badge/Chip: flat (no elevation), pill-shaped, thin border, compact
/// padding, small label. Customise the shadcn-like constants below.
class AppChip extends StatelessWidget {
  /// Single choice among options. A null [onSelected] disables the chip.
  const AppChip.choice({super.key, required this.label, required this.selected, required this.onSelected})
    : _kind = _AppChipKind.choice,
      onPressed = null,
      onDeleted = null,
      icon = null,
      iconColor = null,
      muted = false;

  /// Toggleable filter / multi-select. A null [onSelected] disables the chip.
  const AppChip.filter({super.key, required this.label, required this.selected, required this.onSelected})
    : _kind = _AppChipKind.filter,
      onPressed = null,
      onDeleted = null,
      icon = null,
      iconColor = null,
      muted = false;

  /// Tap to run an action, e.g. add an item.
  const AppChip.action({super.key, required this.label, required this.onPressed, this.icon = Icons.add})
    : _kind = _AppChipKind.action,
      selected = false,
      onSelected = null,
      onDeleted = null,
      iconColor = null,
      muted = false;

  /// Shows a delete button while [onDeleted] is non-null.
  const AppChip.removable({super.key, required this.label, required this.onDeleted, this.muted = false})
    : _kind = _AppChipKind.removable,
      selected = false,
      onSelected = null,
      onPressed = null,
      icon = null,
      iconColor = null;

  /// Display only — the closest analogue to shadcn/ui's <Badge />.
  const AppChip.info({super.key, required this.label, this.icon, this.iconColor, this.muted = false})
    : _kind = _AppChipKind.info,
      selected = false,
      onSelected = null,
      onPressed = null,
      onDeleted = null;

  final _AppChipKind _kind;
  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final VoidCallback? onPressed;
  final VoidCallback? onDeleted;
  final IconData? icon;
  final Color? iconColor;

  /// Uses the muted background instead of the theme's default.
  final bool muted;

  // ---- shadcn/ui-like constants -------------------------------------
  // Pill shape, hairline border, no shadow/elevation, tight padding,
  // small (12px-ish) label — mirrors a Tailwind "rounded-full border
  // px-2.5 py-0.5 text-xs" badge.
  static const _radius = 999.0;
  static const _borderWidth = 1.0;
  static const _labelStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.2);
  static const _padding = EdgeInsets.symmetric(horizontal: 10, vertical: 2);

  OutlinedBorder _shape(Color borderColor) =>
      StadiumBorder(side: BorderSide(color: borderColor, width: _borderWidth));

  @override
  Widget build(BuildContext context) {
    final borderColor = selected ? AppColors.primary : AppColors.border;
    final bg = selected
        ? AppColors.primary
        : muted
        ? AppColors.muted
        : AppColors.background;
    final fg = selected ? AppColors.primaryForeground : AppColors.foreground;

    final text = Text(label, style: _labelStyle.copyWith(color: fg));
    final avatar = icon == null
        ? null
        : Icon(icon, size: _kind == _AppChipKind.action ? 14 : 14, color: iconColor ?? fg);

    // Shared flat/no-elevation look applied to every chip kind. Interactive kinds
    // keep a padded (≥44–48dp) tap target around the compact pill; the display-only
    // `info` badge stays shrink-wrapped since it is not tappable.
    final materialTapSize = _kind == _AppChipKind.info
        ? MaterialTapTargetSize.shrinkWrap
        : MaterialTapTargetSize.padded;

    return switch (_kind) {
      _AppChipKind.choice => ChoiceChip(
        label: text,
        selected: selected,
        onSelected: onSelected,
        avatar: avatar,
        showCheckmark: false,
        shape: _shape(borderColor),
        side: BorderSide(color: borderColor, width: _borderWidth),
        backgroundColor: AppColors.background,
        selectedColor: AppColors.primary,
        elevation: 0,
        pressElevation: 0,
        padding: _padding,
        labelPadding: EdgeInsets.zero,
        materialTapTargetSize: materialTapSize,
        visualDensity: VisualDensity.compact,
      ),
      _AppChipKind.filter => FilterChip(
        label: text,
        selected: selected,
        onSelected: onSelected,
        avatar: avatar,
        showCheckmark: false,
        shape: _shape(borderColor),
        side: BorderSide(color: borderColor, width: _borderWidth),
        backgroundColor: AppColors.background,
        selectedColor: AppColors.primary,
        elevation: 0,
        pressElevation: 0,
        padding: _padding,
        labelPadding: EdgeInsets.zero,
        materialTapTargetSize: materialTapSize,
        visualDensity: VisualDensity.compact,
      ),
      _AppChipKind.action => ActionChip(
        label: Text(label, style: _labelStyle.copyWith(color: AppColors.foreground)),
        avatar: avatar,
        onPressed: onPressed,
        shape: _shape(AppColors.border),
        side: BorderSide(color: AppColors.border, width: _borderWidth),
        backgroundColor: AppColors.background,
        elevation: 0,
        pressElevation: 0,
        padding: _padding,
        labelPadding: EdgeInsets.zero,
        materialTapTargetSize: materialTapSize,
        visualDensity: VisualDensity.compact,
      ),
      _AppChipKind.removable => Chip(
        label: Text(
          label,
          style: _labelStyle.copyWith(color: muted ? AppColors.mutedForeground : AppColors.foreground),
        ),
        onDeleted: onDeleted,
        deleteIconColor: muted ? AppColors.mutedForeground : AppColors.foreground,
        shape: _shape(AppColors.border),
        side: BorderSide(color: AppColors.border, width: _borderWidth),
        backgroundColor: muted ? AppColors.muted : AppColors.background,
        elevation: 0,
        padding: _padding,
        labelPadding: EdgeInsets.zero,
        materialTapTargetSize: materialTapSize,
        visualDensity: VisualDensity.compact,
      ),
      _AppChipKind.info => Chip(
        label: Text(
          label,
          style: _labelStyle.copyWith(color: muted ? AppColors.mutedForeground : AppColors.foreground),
        ),
        avatar: avatar,
        shape: _shape(AppColors.border),
        side: BorderSide(color: AppColors.border, width: _borderWidth),
        backgroundColor: muted ? AppColors.muted : AppColors.background,
        elevation: 0,
        padding: _padding,
        labelPadding: EdgeInsets.zero,
        materialTapTargetSize: materialTapSize,
        visualDensity: VisualDensity.compact,
      ),
    };
  }
}