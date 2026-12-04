/// Skeleton loading kit: [AppSkeleton] (base shimmer block), reusable
/// patterns (table rows, KPI card, detail pane, list cards, product card,
/// bar chart, text lines) and [PageLoadingSkeleton] (full-screen fallback).
///
/// ```dart
/// import 'package:fa26se275_mobile/shared/widgets/skeleton.dart';
/// ```
library;

import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/theme/app_radius.dart';
import '../../core/theme/app_spacing.dart';

// ─── Base block ──────────────────────────────────────────────────────────

/// Base skeleton block: one shimmering placeholder shape.
///
/// Use it directly for a one-off placeholder (a single line, an avatar, an
/// image box) or as the building block of the patterns below.
/// Colours come from the current [Theme], so it
/// follows light/dark mode and the app palette automatically.
///
/// When the OS asks to reduce motion ([MediaQuery.disableAnimationsOf]) the
/// block is rendered as a static colour with no shimmer.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 8,
    this.shape = BoxShape.rectangle,
  });

  /// Round placeholder (avatar, icon, dot) of [size] × [size].
  const AppSkeleton.circle({super.key, double size = 40})
      : width = size,
        height = size,
        borderRadius = 0,
        shape = BoxShape.circle;

  /// Null = fill the width the parent allows (e.g. inside `Expanded`).
  final double? width;

  /// Null = fill the height the parent allows (e.g. inside `AspectRatio`).
  final double? height;

  /// Ignored when [shape] is [BoxShape.circle].
  final double borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Muted secondary surface of the active theme (Material 3 replacement
    // for the deprecated `surfaceVariant`).
    final baseColor = theme.colorScheme.surfaceContainerHighest;
    // Low-alpha white blended onto the base so the highlight stays opaque
    // (Shimmer paints the gradient with srcIn, a translucent stop would let
    // the background show through).
    final highlightColor = Color.alphaBlend(
      Colors.white.withValues(alpha: isDark ? 0.08 : 0.55),
      baseColor,
    );

    final block = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: baseColor,
        shape: shape,
        borderRadius: shape == BoxShape.circle ? null : BorderRadius.circular(borderRadius),
      ),
    );

    // Placeholders carry no information for screen readers; the page-level
    // wrapper (e.g. PageLoadingSkeleton) announces the loading state instead.
    if (MediaQuery.disableAnimationsOf(context)) {
      return ExcludeSemantics(child: block);
    }

    return ExcludeSemantics(
      child: Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: block,
      ),
    );
  }
}

// ─── Patterns ────────────────────────────────────────────────────────────

/// Kind of cell drawn by [TableRowsSkeleton] for each column.
enum ColumnKind {
  /// Long bar that takes the remaining width (flex).
  text,

  /// Round avatar.
  avatar,

  /// Rounded pill, like a status badge.
  badge,

  /// Small dot + short bar, like "● Đang giao".
  iconText,

  /// Square button aligned to the right.
  actions,
}

/// A text-like bar whose width is a fraction of the available width.
/// Needs a bounded width from its parent.
class _FractionBar extends StatelessWidget {
  const _FractionBar({required this.factor, required this.height});

  final double factor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: factor.clamp(0.0, 1.0),
      child: AppSkeleton(height: height, borderRadius: height / 2),
    );
  }
}

/// Placeholder for a list laid out as table rows (orders, transactions,
/// notifications...). Each entry in [columns] decides what one cell looks
/// like, so the skeleton matches the real row layout.
///
/// Renders a plain [Column]; put it inside a scroll view if it can be taller
/// than the screen.
class TableRowsSkeleton extends StatelessWidget {
  const TableRowsSkeleton({
    super.key,
    required this.columns,
    this.rows = 5,
    this.rowHeight = 56,
    this.cellSpacing = AppSpacing.md,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.base),
    this.avatarSize = 36,
    this.badgeWidth = 64,
    this.badgeHeight = 22,
    this.actionSize = 32,
    this.textHeight = 12,
    this.showDividers = true,
  });

  final List<ColumnKind> columns;
  final int rows;
  final double rowHeight;
  final double cellSpacing;
  final EdgeInsetsGeometry padding;
  final double avatarSize;
  final double badgeWidth;
  final double badgeHeight;
  final double actionSize;
  final double textHeight;
  final bool showDividers;

  Widget _cell(ColumnKind kind, int row, int col) {
    switch (kind) {
      case ColumnKind.text:
        // Fixed formula so widths vary between rows but never change on rebuild.
        final factor = 0.55 + ((row * 3 + col * 5) % 4) * 0.12;
        return Expanded(flex: 3, child: _FractionBar(factor: factor, height: textHeight));
      case ColumnKind.avatar:
        return AppSkeleton.circle(size: avatarSize);
      case ColumnKind.badge:
        return AppSkeleton(width: badgeWidth, height: badgeHeight, borderRadius: AppRadius.full);
      case ColumnKind.iconText:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSkeleton.circle(size: textHeight),
            const SizedBox(width: AppSpacing.sm),
            AppSkeleton(width: 56, height: textHeight, borderRadius: textHeight / 2),
          ],
        );
      case ColumnKind.actions:
        return Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppSkeleton(width: actionSize, height: actionSize, borderRadius: AppRadius.sm),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dividerColor = Theme.of(context).colorScheme.outlineVariant;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows; r++) ...[
          Padding(
            padding: padding,
            child: SizedBox(
              height: rowHeight,
              child: Row(
                children: [
                  for (var c = 0; c < columns.length; c++) ...[
                    if (c > 0) SizedBox(width: cellSpacing),
                    _cell(columns[c], r, c),
                  ],
                ],
              ),
            ),
          ),
          if (showDividers && r < rows - 1) Divider(height: 1, thickness: 1, color: dividerColor),
        ],
      ],
    );
  }
}

/// Placeholder for one KPI / summary card: short label on top, round icon
/// and a big number underneath. Put several in a Row/Grid like the real cards.
class StatCardSkeleton extends StatelessWidget {
  const StatCardSkeleton({
    super.key,
    this.labelWidth = 96,
    this.valueWidth = 72,
    this.valueHeight = 28,
    this.iconSize = 40,
    this.padding = const EdgeInsets.all(AppSpacing.base),
  });

  final double labelWidth;
  final double valueWidth;
  final double valueHeight;
  final double iconSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: labelWidth, height: 12, borderRadius: 6),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                AppSkeleton.circle(size: iconSize),
                const SizedBox(width: AppSpacing.md),
                AppSkeleton(width: valueWidth, height: valueHeight, borderRadius: AppRadius.sm),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Placeholder for a detail screen or bottom sheet body: two small badges,
/// a bordered info box with three lines, then three lines of text getting
/// shorter.
class DetailPaneSkeleton extends StatelessWidget {
  const DetailPaneSkeleton({
    super.key,
    this.padding = const EdgeInsets.all(AppSpacing.base),
    this.lineHeight = 12,
    this.boxRadius = AppRadius.lg,
  });

  final EdgeInsetsGeometry padding;
  final double lineHeight;
  final double boxRadius;

  @override
  Widget build(BuildContext context) {
    final borderColor = Theme.of(context).colorScheme.outlineVariant;

    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              AppSkeleton(width: 72, height: 22, borderRadius: AppRadius.full),
              SizedBox(width: AppSpacing.sm),
              AppSkeleton(width: 56, height: 22, borderRadius: AppRadius.full),
            ],
          ),
          const SizedBox(height: AppSpacing.base),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              border: Border.all(color: borderColor),
              borderRadius: BorderRadius.circular(boxRadius),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _FractionBar(factor: 1, height: lineHeight),
                const SizedBox(height: AppSpacing.sm + 2),
                _FractionBar(factor: 0.85, height: lineHeight),
                const SizedBox(height: AppSpacing.sm + 2),
                _FractionBar(factor: 0.7, height: lineHeight),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.base),
          LinesSkeleton(lines: 3, lineHeight: lineHeight),
        ],
      ),
    );
  }
}

/// Placeholder for a vertical list of cards (orders, vouchers, addresses...):
/// title + subtitle on the left, a value/amount on the right.
class ListItemCardSkeleton extends StatelessWidget {
  const ListItemCardSkeleton({
    super.key,
    this.items = 3,
    this.spacing = AppSpacing.md,
    this.padding = const EdgeInsets.all(AppSpacing.base),
    this.valueWidth = 64,
  });

  final int items;
  final double spacing;
  final EdgeInsetsGeometry padding;
  final double valueWidth;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: padding,
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FractionBar(factor: 0.7, height: 14),
                        SizedBox(height: AppSpacing.sm),
                        _FractionBar(factor: 0.45, height: 12),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.base),
                  AppSkeleton(width: valueWidth, height: 16, borderRadius: 8),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Placeholder for one product / recipe tile in a grid: square image on top,
/// title, subtitle and two small badges. Use one per grid cell.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({
    super.key,
    this.imageAspectRatio = 1,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final double imageAspectRatio;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: imageAspectRatio,
            child: const AppSkeleton(borderRadius: 0),
          ),
          Padding(
            padding: padding,
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FractionBar(factor: 0.85, height: 14),
                SizedBox(height: 6),
                _FractionBar(factor: 0.55, height: 12),
                SizedBox(height: 10),
                Row(
                  children: [
                    AppSkeleton(width: 48, height: 18, borderRadius: AppRadius.full),
                    SizedBox(width: 6),
                    AppSkeleton(width: 40, height: 18, borderRadius: AppRadius.full),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder for a bar chart (revenue by month, orders by day...).
/// Bar heights use a fixed formula on the index — no `Random()` — so they
/// stay the same on every rebuild.
class BarChartSkeleton extends StatelessWidget {
  const BarChartSkeleton({
    super.key,
    this.bars = 12,
    this.height = 280,
    this.barSpacing = AppSpacing.sm,
    this.barRadius = AppRadius.sm,
  });

  final int bars;
  final double height;
  final double barSpacing;
  final double barRadius;

  /// 28%–92% of [height], deterministic per index.
  double _barHeight(int i) => height * (28 + (i * 37) % 65) / 100;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < bars; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: barSpacing / 2),
                child: AppSkeleton(height: _barHeight(i), borderRadius: barRadius),
              ),
            ),
        ],
      ),
    );
  }
}

/// A few lines of placeholder text, each shorter than the one before, with
/// the last line clearly the shortest. For descriptions, notes, addresses.
///
/// [width] null = use the parent's width (needs a bounded width).
class LinesSkeleton extends StatelessWidget {
  const LinesSkeleton({
    super.key,
    this.lines = 2,
    this.width,
    this.lineHeight = 12,
    this.spacing = AppSpacing.sm,
  });

  final int lines;
  final double? width;
  final double lineHeight;
  final double spacing;

  double _factor(int i) {
    if (lines > 1 && i == lines - 1) return 0.55;
    return 1.0 - i * 0.1;
  }

  @override
  Widget build(BuildContext context) {
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines; i++) ...[
          if (i > 0) SizedBox(height: spacing),
          _FractionBar(factor: _factor(i), height: lineHeight),
        ],
      ],
    );
    return width == null ? column : SizedBox(width: width, child: column);
  }
}

/// Placeholder for one form field shaped like `AppInput`: an optional label
/// line above a 48dp rounded input box. Pass `labelWidth: null` for fields
/// whose label sits inside the box (e.g. a dropdown with `labelText`).
class FormFieldSkeleton extends StatelessWidget {
  const FormFieldSkeleton({
    super.key,
    this.labelWidth = 96,
    this.fieldHeight = kMinInteractiveDimension,
    this.borderRadius = AppRadius.md,
  });

  final double? labelWidth;
  final double fieldHeight;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelWidth != null) ...[
          AppSkeleton(width: labelWidth, height: 14, borderRadius: 7),
          const SizedBox(height: 6),
        ],
        AppSkeleton(height: fieldHeight, borderRadius: borderRadius),
      ],
    );
  }
}

// ─── Full page ───────────────────────────────────────────────────────────

/// Whole-screen fallback while a screen loads its first data: a title, a
/// subtitle and one large rounded content block filling the rest.
///
/// The content block uses `Expanded`, so give it a bounded height (e.g. use
/// it as a `Scaffold.body`, not inside a scroll view).
class PageLoadingSkeleton extends StatelessWidget {
  const PageLoadingSkeleton({
    super.key,
    this.padding = const EdgeInsets.all(AppSpacing.base),
    this.titleWidth = 160,
    this.titleHeight = 28,
    this.subtitleWidth = 220,
    this.subtitleHeight = 14,
    this.contentRadius = AppRadius.xl,
    this.semanticLabel = 'Đang tải trang',
  });

  final EdgeInsetsGeometry padding;
  final double titleWidth;
  final double titleHeight;
  final double subtitleWidth;
  final double subtitleHeight;
  final double contentRadius;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSkeleton(width: titleWidth, height: titleHeight, borderRadius: AppRadius.sm),
            const SizedBox(height: AppSpacing.sm),
            AppSkeleton(width: subtitleWidth, height: subtitleHeight, borderRadius: subtitleHeight / 2),
            const SizedBox(height: AppSpacing.lg),
            Expanded(
              child: AppSkeleton(width: double.infinity, borderRadius: contentRadius),
            ),
          ],
        ),
      ),
    );
  }
}
