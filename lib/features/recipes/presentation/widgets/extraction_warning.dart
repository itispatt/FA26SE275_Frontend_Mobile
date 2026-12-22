import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/models/recipe_video_extraction_models.dart';

/// Display-only markers for recipes extracted from a video: where a number
/// doesn't add up, was estimated or is missing. Whether an item is in the catalog yet isn't
/// shown to customers. Nothing here is tappable.
///
/// Colors on the recipe page each mean one thing: amber = worth checking
/// (AI estimate, numbers that don't add up), grey = no information. Red is
/// kept for the customer's own allergens only, so an AI estimate is amber
/// too, told apart by its sparkle icon.

({Color foreground, Color background, IconData icon}) _tone(WarningSeverity severity) => switch (severity) {
  WarningSeverity.high => (
    foreground: AppColors.warning,
    background: AppColors.warning.withValues(alpha: 0.1),
    icon: Icons.auto_awesome_outlined,
  ),
  WarningSeverity.medium => (
    foreground: AppColors.warning,
    background: AppColors.warning.withValues(alpha: 0.1),
    icon: Icons.warning_amber_rounded,
  ),
  WarningSeverity.info => (
    foreground: AppColors.mutedForeground,
    background: AppColors.muted,
    icon: Icons.info_outline,
  ),
};

/// The most severe of [list] (null when empty).
WarningSeverity? worstSeverity(Iterable<RecipeQualityWarning> list) {
  WarningSeverity? worst;
  for (final d in list) {
    if (worst == null || d.severity.index < worst.index) worst = d.severity;
  }
  return worst;
}

/// Small pill, colored by [severity].
class ExtractionWarningBadge extends StatelessWidget {
  const ExtractionWarningBadge({super.key, required this.severity, required this.label});

  final WarningSeverity severity;
  final String label;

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
              label,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: tone.foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// One warning as a single line (severity icon + text, no pill), for an
/// ingredient row. A "missing" warning tied to steps is worded from those
/// steps: the BE's sentence repeats the ingredient name shown just above.
class CompactWarningLine extends StatelessWidget {
  const CompactWarningLine({super.key, required this.warning});

  final RecipeQualityWarning warning;

  static String textOf(RecipeQualityWarning warning) => warning.type == 'MISSING' && warning.steps.isNotEmpty
      ? 'Chưa rõ lượng dùng ở bước ${warning.steps.join(', ')}'
      : warning.message;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(warning.severity);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: Icon(tone.icon, size: 14, color: tone.foreground)),
        const SizedBox(width: 4),
        Expanded(
          child: Text(textOf(warning), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tone.foreground)),
        ),
      ],
    );
  }
}

/// Notice at the top of an AI-extracted recipe: the content may be wrong, so
/// the customer should double-check it. Only this fixed sentence: warnings
/// are marked where they apply (ingredient rows, step chips, "Chưa rõ"
/// values), so they aren't repeated here.
///
/// Always amber ("worth checking"), whatever the warnings.
class ExtractionSummaryBanner extends StatelessWidget {
  const ExtractionSummaryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final tone = _tone(WarningSeverity.medium);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(color: tone.background, borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Row(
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
    );
  }
}

/// Shared wording for "this recipe came from AI" — used on the recipe page
/// and in the confirm step before extraction.
const aiRecipeNotice =
    'Công thức này do AI trích xuất từ video nên có thể chưa chính xác. '
    'Hãy kiểm tra kỹ nguyên liệu, định lượng, thời gian và các bước trước khi làm theo.';
