import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/quantity_utils.dart';
import '../../../../shared/widgets/status_tone_badge.dart';
import '../../data/models/recipe_suggestion_models.dart';

/// Ingredient match for one suggested recipe (`POST /recipe-suggestions`):
/// count + fulfillment percentage, a progress bar, how many servings the
/// amounts cover, an allergy warning, then each recipe ingredient's status.
/// Shown inside each result card and, for a recipe opened from there, on its
/// detail screen.
class RecipeMatchSummary extends StatelessWidget {
  const RecipeMatchSummary({
    super.key,
    required this.match,
    required this.yourIngredients,
    this.showAllergyWarning = true,
  });

  final SuggestedRecipeMatch match;

  /// What the search sent, by ingredient id (the response's
  /// `selectedIngredients`): says per row why an amount couldn't be compared.
  final Map<String, SelectedIngredient> yourIngredients;

  /// False where the screen already flags the customer's allergens.
  final bool showAllergyWarning;

  /// ≥ 80% → success, ≥ 50% → warning, otherwise neutral.
  Color get _tone {
    if (match.fulfillment >= 0.8) return AppColors.success;
    if (match.fulfillment >= 0.5) return AppColors.warning;
    return AppColors.mutedForeground;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final percent = (match.fulfillment * 100).round();
    final possibleServings = match.possibleServings;
    final allergyNames = match.myAllergenWarnings.map((a) => a.name).join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Có ${match.matchedIngredientCount}/${match.totalIngredientCount} nguyên liệu',
                style: theme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '$percent%',
              style: theme.labelLarge?.copyWith(color: _tone, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          label: 'Đáp ứng $percent phần trăm',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: match.fulfillment.clamp(0.0, 1.0),
              minHeight: 6,
              color: _tone,
              backgroundColor: AppColors.muted,
            ),
          ),
        ),
        // Null when nothing could be compared or something is missing — then
        // hidden rather than shown as 0.
        if (possibleServings != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              const Icon(Icons.people_outline, size: 16, color: AppColors.primary),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Làm được khoảng ${formatQuantity(possibleServings, decimals: 2)} phần ăn',
                  style: theme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
        // Suggestions never hide recipes with the customer's allergens, so warn loudly.
        if (showAllergyWarning && allergyNames.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          StatusToneBadge(
            label: 'Có chất bạn dị ứng: $allergyNames',
            icon: Icons.warning_amber_rounded,
            tone: StatusTone.danger,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        if (match.ingredients.isNotEmpty)
          _GroupedChecks(checks: match.ingredients, yourIngredients: yourIngredients)
        else
          _LegacyChips(match: match),
      ],
    );
  }
}

/// "Còn thiếu" (missing, then not enough — each with the amount to buy)
/// above "Đã có" (names only: nothing to buy), all as rows. An
/// unknown-amount row gets a "?" and the reason only when the customer typed
/// amounts: without any, every owned ingredient is unknown and the mark
/// would just be noise.
class _GroupedChecks extends StatelessWidget {
  const _GroupedChecks({required this.checks, required this.yourIngredients});

  final List<IngredientCheck> checks;
  final Map<String, SelectedIngredient> yourIngredients;

  /// Why [check]'s amount couldn't be compared, from what the customer sent.
  String _unknownReason(IngredientCheck check) {
    final yours = yourIngredients[check.ingredientId];
    if (yours == null || !yours.hasAmount) return 'chưa nhập lượng';
    if (check.requiredQuantity == null) return 'chưa rõ lượng cần';
    return 'khác đơn vị';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final groupTitle = theme.labelMedium?.copyWith(color: AppColors.mutedForeground, fontWeight: FontWeight.w600);
    final short = [
      ...checks.where((c) => c.status == IngredientCheckStatus.missing),
      ...checks.where((c) => c.status == IngredientCheckStatus.notEnough),
    ];
    final have = checks
        .where((c) => c.status == IngredientCheckStatus.enough || c.status == IngredientCheckStatus.unknownQuantity)
        .toList();
    final sentAmounts = yourIngredients.values.any((i) => i.hasAmount);
    bool isUnknown(IngredientCheck c) => sentAmounts && c.status == IngredientCheckStatus.unknownQuantity;
    final anyUnknown = have.any(isUnknown);
    // Only the marks this card uses. Without amounts a check means "have it"
    // (types only), with them "enough".
    final legend = [
      if (short.any((c) => c.status == IngredientCheckStatus.missing)) (_Mark.missing, 'chưa có'),
      if (short.any((c) => c.status == IngredientCheckStatus.notEnough)) (_Mark.notEnough, 'có nhưng thiếu'),
      if (anyUnknown) (_Mark.unknown, 'chưa so được lượng'),
      if (have.any((c) => !isUnknown(c))) (_Mark.enough, sentAmounts ? 'đủ' : 'đã có'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (legend.length > 1) ...[
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              for (final (mark, text) in legend)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(mark.icon, size: 14, color: mark.color),
                    const SizedBox(width: 4),
                    Text(text, style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (short.isEmpty)
          Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: AppColors.success),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  anyUnknown || !sentAmounts ? 'Đã có đủ các loại nguyên liệu' : 'Đã đủ nguyên liệu!',
                  style: theme.bodySmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          )
        else ...[
          Text('Còn thiếu (${short.length})', style: groupTitle),
          const SizedBox(height: AppSpacing.xs),
          for (final check in short) _CheckRow(check: check),
        ],
        if (have.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Đã có (${have.length})', style: groupTitle),
          const SizedBox(height: AppSpacing.xs),
          for (final check in have)
            _CheckRow(check: check, unknownReason: isUnknown(check) ? _unknownReason(check) : null),
        ],
      ],
    );
  }
}

/// The per-row status marks, shared by [_CheckRow] and the legend above the
/// groups so the two can't drift apart.
enum _Mark {
  missing(Icons.cancel_outlined, AppColors.warning),
  notEnough(Icons.error_outline, AppColors.warning),
  unknown(Icons.help_outline, AppColors.mutedForeground),
  enough(Icons.check_circle_outline, AppColors.success);

  const _Mark(this.icon, this.color);

  final IconData icon;
  final Color color;
}

/// One recipe ingredient on one line: icon, name, and a right-aligned label.
/// Under "Còn thiếu" the label is what to buy (missing → amber cross, "5 g";
/// not enough → amber warning, "thiếu 100 g"). Under "Đã có": enough → green
/// check with what the recipe needs, now covered ("đủ 2 quả", in green); a
/// neutral "?" with the short [unknownReason] when the amount couldn't be
/// compared; a bare check when no amount was sent (types only).
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check, this.unknownReason});

  final IngredientCheck check;

  /// Owned, but the amount couldn't be compared with the recipe's: why.
  final String? unknownReason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final required = check.requiredQuantity;
    final shortage = check.shortageQuantity;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    TextStyle? strong(_Mark mark) => theme.bodySmall?.copyWith(color: mark.color, fontWeight: FontWeight.w600);
    final (_Mark mark, String? label, TextStyle? labelStyle) = switch (check.status) {
      IngredientCheckStatus.missing => (
        _Mark.missing,
        required == null ? 'chưa có' : formatAmount(required, check.unitName),
        strong(_Mark.missing),
      ),
      IngredientCheckStatus.notEnough => (
        _Mark.notEnough,
        shortage == null ? 'chưa đủ' : 'thiếu ${formatAmount(shortage, check.unitName)}',
        strong(_Mark.notEnough),
      ),
      // Green but not bold, so the shortages above stay the loudest.
      IngredientCheckStatus.enough => (
        _Mark.enough,
        required == null ? null : 'đủ ${formatAmount(required, check.unitName)}',
        theme.bodySmall?.copyWith(color: _Mark.enough.color),
      ),
      IngredientCheckStatus.unknownQuantity => (
        unknownReason == null ? _Mark.enough : _Mark.unknown,
        unknownReason,
        muted,
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(mark.icon, size: 16, color: mark.color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(child: Text(check.ingredientName, style: theme.bodySmall)),
          if (label != null) ...[const SizedBox(width: AppSpacing.sm), Text(label, style: labelStyle)],
        ],
      ),
    );
  }
}

/// Have / missing name chips, for a BE that doesn't send `ingredients` yet.
class _LegacyChips extends StatelessWidget {
  const _LegacyChips({required this.match});

  final SuggestedRecipeMatch match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (match.matchedIngredients.isNotEmpty) ...[
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [for (final name in match.matchedIngredients) _IngredientChip(label: name, have: true)],
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (match.missingIngredients.isEmpty)
          Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: AppColors.success),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Đã đủ nguyên liệu!',
                style: theme.bodySmall?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
              ),
            ],
          )
        else ...[
          Text('Còn thiếu', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [for (final name in match.missingIngredients) _IngredientChip(label: name, have: false)],
          ),
        ],
      ],
    );
  }
}

/// Have → green tint with a check; missing → amber with a cross, so the
/// two lists read as a matching pair.
class _IngredientChip extends StatelessWidget {
  const _IngredientChip({required this.label, required this.have});

  final String label;
  final bool have;

  @override
  Widget build(BuildContext context) => StatusToneBadge(
    label: label,
    tone: have ? StatusTone.success : StatusTone.warning,
    icon: have ? Icons.check : Icons.close,
  );
}
