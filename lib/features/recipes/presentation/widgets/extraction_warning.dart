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

/// Notice at the top of an AI-extracted recipe: the content may be wrong, so
/// the customer should double-check it. Per-row warnings are shown inline
/// under the ingredient / time they refer to; only the ones that no longer
/// map to a row are listed here.
class ExtractionSummaryBanner extends StatelessWidget {
  const ExtractionSummaryBanner({super.key, required this.warnings});

  final RecipeExtractionWarnings warnings;

  /// Shown right after extraction, or whenever the recipe carries warnings.
  static bool hasContent(RecipeExtractionWarnings warnings, bool fromVideoExtraction) =>
      fromVideoExtraction || !warnings.isEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final severity = worstSeverity(warnings.all) ?? DiscrepancySeverity.info;
    final tone = _tone(warnings.isEmpty ? DiscrepancySeverity.info : severity);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(tone.icon, size: 18, color: tone.foreground),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  aiRecipeNotice,
                  style: theme.bodyMedium?.copyWith(color: tone.foreground, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          if (warnings.orphan.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            ExtractionWarningList(warnings: warnings.orphan, suffix: 'Nguyên liệu này đã được sửa hoặc xoá.'),
          ],
        ],
      ),
    );
  }
}

/// Shared wording for "this recipe came from AI" — used on the recipe page
/// and in the confirm step before extraction.
const aiRecipeNotice =
    'Công thức này do AI tạo từ video nên có thể chưa chính xác. '
    'Hãy kiểm tra kỹ nguyên liệu, định lượng, thời gian và các bước trước khi làm theo.';
