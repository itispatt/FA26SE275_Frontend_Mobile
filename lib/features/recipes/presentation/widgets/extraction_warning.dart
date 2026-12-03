import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/models/recipe_video_extraction_models.dart';

/// Display-only markers for recipes extracted from a video: where a number
/// doesn't add up or is missing, and catalog items AI created that staff
/// haven't approved yet. Nothing here is tappable.

({Color foreground, Color background, IconData icon}) _tone(DiscrepancySeverity severity) => switch (severity) {
  DiscrepancySeverity.high => (
    foreground: AppColors.destructive,
    background: AppColors.destructive.withValues(alpha: 0.1),
    icon: Icons.warning_amber_rounded,
  ),
  DiscrepancySeverity.medium => (
    foreground: AppColors.warning,
    background: AppColors.warning.withValues(alpha: 0.1),
    icon: Icons.warning_amber_rounded,
  ),
  DiscrepancySeverity.info => (
    foreground: AppColors.mutedForeground,
    background: AppColors.muted,
    icon: Icons.info_outline,
  ),
};

String _severityLabel(DiscrepancySeverity severity) => switch (severity) {
  DiscrepancySeverity.high => 'AI ước lượng, nên kiểm tra',
  DiscrepancySeverity.medium => 'Video có số không khớp',
  DiscrepancySeverity.info => 'Thiếu dữ liệu',
};

/// The most severe of [list] (null when empty).
DiscrepancySeverity? worstSeverity(Iterable<RecipeExtractionDiscrepancy> list) {
  DiscrepancySeverity? worst;
  for (final d in list) {
    if (worst == null || d.severity.index < worst.index) worst = d.severity;
  }
  return worst;
}

/// Small pill, colored by [severity]; [label] defaults to the severity's own.
class ExtractionWarningBadge extends StatelessWidget {
  const ExtractionWarningBadge({super.key, required this.severity, this.label});

  final DiscrepancySeverity severity;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(severity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(AppRadius.full)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(tone.icon, size: 12, color: tone.foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label ?? _severityLabel(severity),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: tone.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Severity-colored icon alone, for tight spots (the stats row).
class ExtractionWarningIcon extends StatelessWidget {
  const ExtractionWarningIcon({super.key, required this.severity, this.size = 14});

  final DiscrepancySeverity severity;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(severity);
    return Icon(tone.icon, size: size, color: tone.foreground);
  }
}

/// One badge + the BE's message per discrepancy, stacked.
class ExtractionWarningList extends StatelessWidget {
  const ExtractionWarningList({super.key, required this.warnings, this.suffix});

  final List<RecipeExtractionDiscrepancy> warnings;

  /// Extra muted line under each message (e.g. "the ingredient was edited").
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < warnings.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          ExtractionWarningBadge(severity: warnings[i].severity),
          const SizedBox(height: 2),
          Text(warnings[i].message, style: theme.bodySmall),
          if (suffix != null)
            Text(suffix!, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground, fontStyle: FontStyle.italic)),
        ],
      ],
    );
  }
}

/// "Mới · chờ duyệt" marker for an `AI_GENERATED` ingredient/tool.
class PendingCatalogBadge extends StatelessWidget {
  const PendingCatalogBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.border),
      ),
      child: const Text(
        'Mới · chờ duyệt',
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.mutedForeground),
      ),
    );
  }
}

/// Summary at the top of a recipe: how many points to check, warnings that
/// no longer map to an ingredient row, pending catalog items and, right
/// after extraction, a general "AI made this" reminder.
class ExtractionSummaryBanner extends StatelessWidget {
  const ExtractionSummaryBanner({
    super.key,
    required this.warnings,
    required this.pendingItemCount,
    required this.showAiReminder,
  });

  final RecipeExtractionWarnings warnings;
  final int pendingItemCount;
  final bool showAiReminder;

  /// Whether the banner has anything to show at all.
  static bool hasContent(RecipeExtractionWarnings warnings, int pendingItemCount, bool showAiReminder) =>
      !warnings.isEmpty || pendingItemCount > 0 || showAiReminder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final parts = [
      if (warnings.ingredientCount > 0) '${warnings.ingredientCount} về nguyên liệu',
      if (warnings.timeCount > 0) '${warnings.timeCount} về thời gian',
      if (warnings.missingCount > 0) '${warnings.missingCount} thiếu dữ liệu',
    ];
    final severity = worstSeverity(warnings.all) ?? DiscrepancySeverity.info;
    final tone = _tone(warnings.isEmpty ? DiscrepancySeverity.info : severity);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!warnings.isEmpty)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(tone.icon, size: 18, color: tone.foreground),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Công thức được AI tạo từ video. Có ${warnings.all.length} điểm cần kiểm tra: ${parts.join(', ')}.',
                    style: theme.bodyMedium?.copyWith(color: tone.foreground, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          if (warnings.orphan.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            ExtractionWarningList(warnings: warnings.orphan, suffix: 'Nguyên liệu này đã được sửa hoặc xoá.'),
          ],
          if (pendingItemCount > 0) ...[
            if (!warnings.isEmpty) const SizedBox(height: AppSpacing.sm),
            Text(
              '$pendingItemCount nguyên liệu/dụng cụ mới do AI nhận diện, đang chờ duyệt.',
              style: theme.bodySmall,
            ),
          ],
          if (showAiReminder) ...[
            if (!warnings.isEmpty || pendingItemCount > 0) const SizedBox(height: AppSpacing.xs),
            Text(
              'Nội dung do AI tạo, hãy xem lại tên nguyên liệu, các bước và danh mục trước khi dùng.',
              style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
            ),
          ],
        ],
      ),
    );
  }
}
