import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/models/recipe_video_extraction_models.dart';

/// Where in the video a value of an AI-extracted recipe came from
/// (`quality.sources`). Display-only; the times are the AI's own notes, so
/// they are shown for reference and don't seek the video.

String channelLabel(String channel) => switch (channel) {
  'SPEECH' => 'Giọng nói',
  'ON_SCREEN_TEXT' => 'Chữ trên màn hình',
  'VISUAL' => 'Hình ảnh',
  _ => channel,
};

/// "“100g đường” · 05:56 · Giọng nói".
String evidenceLabel(RecipeQualityEvidence evidence) => [
  if (evidence.text?.trim() case final text? when text.isNotEmpty) '“$text”',
  if (evidence.at case final at? when at.isNotEmpty) at,
  channelLabel(evidence.channel),
].join(' · ');

/// Source of a single value (amount, duration, servings): its evidence, or
/// "AI ước lượng". Null when there is nothing worth showing.
String? sourceValueLabel(RecipeQualitySource? source) {
  if (source == null) return null;
  if (source.source == 'ESTIMATED') return 'AI ước lượng';
  if (source.evidence.isEmpty) return null;
  return source.evidence.map(evidenceLabel).join('; ');
}

/// Source of a step's instruction: "05:53–06:13 · Giọng nói, Hình ảnh".
String? stepInstructionLabel(RecipeQualitySource? source) {
  if (source == null) return null;
  if (source.source == 'ESTIMATED') return 'AI tự suy ra bước này';
  final range = [source.from, source.to].whereType<String>().where((t) => t.isNotEmpty).join('–');
  final channels = source.channels.map(channelLabel).join(', ');
  final text = [if (range.isNotEmpty) range, if (channels.isNotEmpty) channels].join(' · ');
  return text.isEmpty ? 'Có trong video' : text;
}

/// One muted line under an ingredient: where its amount came from.
class SourceNote extends StatelessWidget {
  const SourceNote({super.key, required this.text, this.estimated = false});

  final String text;

  /// Guessed by the AI rather than taken from the video.
  final bool estimated;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          // Green = taken from the video, amber = guessed by the AI.
          child: Icon(
            estimated ? Icons.auto_awesome_outlined : Icons.smart_display_outlined,
            size: 14,
            color: estimated ? AppColors.warning : AppColors.accent,
          ),
        ),
        const SizedBox(width: 4),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

/// What an ingredient row's chip says, most urgent first: numbers that don't
/// add up > AI guess > unknown amount > plain source.
enum IngredientStatus { check, estimated, unknown, source }

/// [IngredientStatus] of a row from its warnings and amount source; null
/// when there is nothing to show (no chip, row not tappable).
IngredientStatus? ingredientStatus(List<RecipeQualityWarning> warnings, RecipeQualitySource? source) {
  final types = warnings.map((w) => w.type).toSet();
  if (types.contains('MISMATCH') || types.contains('UNIT_MISMATCH')) return IngredientStatus.check;
  if (types.contains('ESTIMATED') || source?.source == 'ESTIMATED') return IngredientStatus.estimated;
  if (types.contains('MISSING')) return IngredientStatus.unknown;
  if (sourceValueLabel(source) != null) return IngredientStatus.source;
  return null;
}

/// Pill after an ingredient's name, e.g. "▶ Nguồn ⌄" or "⚠ Kiểm tra ⌄":
/// its color says the row's state (amber = worth checking, grey = plain or
/// unknown) and the arrow that the row opens to show the warnings and where
/// the amount came from. The row itself handles the tap.
class IngredientStatusChip extends StatelessWidget {
  const IngredientStatusChip({super.key, required this.status, required this.open});

  final IngredientStatus status;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final amber = status == IngredientStatus.check || status == IngredientStatus.estimated;
    final (IconData icon, String label) = switch (status) {
      IngredientStatus.check => (Icons.warning_amber_rounded, 'Kiểm tra'),
      IngredientStatus.estimated => (Icons.auto_awesome_outlined, 'AI ước lượng'),
      IngredientStatus.unknown => (Icons.info_outline, 'Chưa rõ'),
      IngredientStatus.source => (Icons.smart_display_outlined, 'Nguồn'),
    };
    // Amber keeps its color; a grey chip turns terracotta ("tappable") once open.
    final color = amber ? AppColors.warning : (open ? AppColors.primary : AppColors.mutedForeground);
    final Color background = amber
        ? AppColors.warning.withValues(alpha: open ? 0.18 : 0.1)
        : (open ? AppColors.primaryContainer.withValues(alpha: 0.4) : AppColors.surfaceContainerLow);
    final Color border = amber
        ? AppColors.warning.withValues(alpha: 0.3)
        : (open ? AppColors.primaryContainer : AppColors.border);
    return Container(
      padding: const EdgeInsets.only(left: 6, right: 2, top: 1, bottom: 1),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: border),
        color: background,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 3),
          Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w500)),
          Icon(open ? Icons.expand_less : Icons.expand_more, size: 16, color: color),
        ],
      ),
    );
  }
}

/// Under a step's instruction: one line saying where in the video the step
/// is; tap it to see where its duration and amounts came from.
class StepSourcePanel extends StatefulWidget {
  const StepSourcePanel({super.key, required this.header, this.details = const []});

  /// [stepInstructionLabel], or null when only [details] are known.
  final String? header;

  /// (what, where from), e.g. ('Đường', '“100g đường” · 05:56 · Giọng nói').
  final List<(String, String)> details;

  @override
  State<StepSourcePanel> createState() => _StepSourcePanelState();
}

class _StepSourcePanelState extends State<StepSourcePanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final canOpen = widget.details.isNotEmpty;
    final header = Row(
      children: [
        const Icon(Icons.smart_display_outlined, size: 14, color: AppColors.accent),
        const SizedBox(width: 4),
        Expanded(child: Text('Trong video: ${widget.header ?? 'xem chi tiết'}', style: muted)),
        if (canOpen) Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18, color: AppColors.mutedForeground),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canOpen)
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48), child: Center(child: header)),
            ),
          )
        else
          Padding(padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs), child: header),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 18, bottom: AppSpacing.xs),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (what, from) in widget.details)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '$what: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                          TextSpan(text: from),
                        ],
                      ),
                      style: muted,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
