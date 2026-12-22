import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/recipe_video_extraction_models.dart';

/// Green = from the video, amber = AI estimate, grey = unknown: the same
/// meanings as the page's markers.
///
/// How many values of an extracted recipe the video gave, the AI guessed or
/// nobody knows (`quality.summary`). Says nothing about being right: a video
/// can state a wrong amount.
class RecipeSourceCard extends StatelessWidget {
  const RecipeSourceCard({super.key, required this.summary, this.servingsSource});

  final RecipeQualitySummary summary;

  /// Where the number of servings came from (`sourceValueLabel`).
  final String? servingsSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final sources = [
      (label: 'Có trong video', count: summary.fromVideo, color: AppColors.accent),
      (label: 'AI ước lượng', count: summary.estimated, color: AppColors.warning),
      (label: 'Video không nói', count: summary.missing, color: AppColors.sidebarBorder),
    ].where((s) => s.count > 0).toList();

    Widget row(String label, String value, {Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          if (color != null) ...[
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(child: Text(label, style: theme.bodyMedium)),
          const SizedBox(width: AppSpacing.sm),
          Text(value, style: theme.titleSmall),
        ],
      ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Thông tin lấy từ đâu?', style: theme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          // The rows below say the same in words.
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: SizedBox(
                height: 10,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final s in sources)
                      Expanded(flex: s.count, child: ColoredBox(color: s.color)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final s in sources) row(s.label, '${s.count}/${summary.total} mục', color: s.color),
          if (servingsSource case final text?) ...[
            const SizedBox(height: AppSpacing.xs),
            Text('Khẩu phần: $text', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          ],
        ],
      ),
    );
  }
}
