import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/quantity_utils.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/recipe_source_stats.dart';

/// How much of an extracted recipe the video gave and how much the AI guessed.
class RecipeSourceCard extends StatelessWidget {
  const RecipeSourceCard({super.key, required this.stats});

  final RecipeSourceStats stats;

  static const _sectionLabels = {
    'recipeInfo': 'Thông tin chung',
    'ingredients': 'Nguyên liệu',
    'tools': 'Dụng cụ',
    'steps': 'Các bước',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final sources = [
      (label: 'Có trong video', percent: stats.stated, color: AppColors.accent),
      (label: 'AI ước lượng', percent: stats.estimated, color: AppColors.secondary),
      (label: 'Hệ thống tự tính', percent: stats.derived, color: AppColors.active),
      (label: 'Không có thông tin', percent: stats.missing, color: AppColors.sidebarBorder),
    ].where((s) => s.percent > 0).toList();
    final sections = stats.sections.where((s) => _sectionLabels.containsKey(s.key)).toList();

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
                      Expanded(flex: (s.percent * 10).round(), child: ColoredBox(color: s.color)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final s in sources) row(s.label, '${formatVnNumber(s.percent)}%', color: s.color),
          if (sections.isNotEmpty)
            Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text('Xem theo từng phần', style: theme.labelLarge),
                subtitle: Text(
                  'Tỷ lệ có trong video',
                  style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
                ),
                children: [for (final s in sections) row(_sectionLabels[s.key]!, '${formatVnNumber(s.stated)}%')],
              ),
            ),
        ],
      ),
    );
  }
}
