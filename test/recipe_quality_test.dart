import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fa26se275_mobile/features/recipes/data/models/recipe_video_extraction_models.dart';
import 'package:fa26se275_mobile/features/recipes/domain/entities/recipe.dart';
import 'package:fa26se275_mobile/features/recipes/presentation/widgets/extraction_warning.dart';
import 'package:fa26se275_mobile/features/recipes/presentation/widgets/quality_source.dart';
import 'package:fa26se275_mobile/features/recipes/presentation/widgets/recipe_source_card.dart';

final _quality = {
  'summary': {'fromVideo': 19, 'estimated': 0, 'missing': 11},
  'warnings': [
    {'type': 'MISSING', 'recipeIngredientId': 'oil', 'steps': [6], 'message': 'Dầu ăn: video không nói rõ lượng ở bước 6.'},
    {'type': 'ESTIMATED', 'recipeIngredientId': 'oil', 'message': 'Dầu ăn: AI ước lượng.'},
    {'type': 'MISMATCH', 'recipeIngredientId': 'gone', 'steps': [2], 'message': 'Đường: lệch.'},
    {'type': 'MISSING', 'message': 'Khẩu phần: video không nói.'},
  ],
  'sources': [
    {'field': 'STEP_INSTRUCTION', 'step': 7, 'source': 'FROM_VIDEO', 'channels': ['SPEECH', 'VISUAL'], 'from': '05:53', 'to': '06:13'},
    {
      'field': 'STEP_INGREDIENT_QUANTITY', 'recipeIngredientId': 'sugar', 'step': 7, 'source': 'FROM_VIDEO',
      'evidence': [{'channel': 'SPEECH', 'at': '05:56', 'text': '100g đường'}],
    },
  ],
};

void main() {
  test('parses summary, warnings and sources; missing fields are tolerated', () {
    final q = RecipeQuality.fromJson(_quality);
    expect(q.summary!.total, 30);
    expect(q.warnings, hasLength(4));
    expect(q.warnings.first.steps, [6]);
    expect(q.warnings.last.recipeIngredientId, isNull);
    expect(q.sources.first.channels, ['SPEECH', 'VISUAL']);
    expect(q.sources.last.evidence.single.text, '100g đường');
    expect(q.hasContent, isTrue);
  });

  test('an old recipe (no summary, empty lists) or no body counts as empty', () {
    final old = RecipeQuality.fromJson({'warnings': [], 'sources': []});
    expect(old.summary, isNull);
    expect(old.hasContent, isFalse);
    expect(RecipeQuality.fromJson(null).hasContent, isFalse);
  });

  test('severity follows the warning type', () {
    WarningSeverity of(String type) => RecipeQualityWarning(type: type, message: '').severity;
    expect(of('ESTIMATED'), WarningSeverity.high);
    expect(of('MISMATCH'), WarningSeverity.medium);
    expect(of('UNIT_MISMATCH'), WarningSeverity.medium);
    expect(of('MISSING'), WarningSeverity.info);
  });

  test('groups by ingredient row; the rest is not attached', () {
    final w = RecipeExtractionWarnings(RecipeQuality.fromJson(_quality).warnings, ingredientIds: {'oil', 'sugar'});
    expect(w.forIngredient('oil'), hasLength(2));
    expect(w.forIngredient('gone'), isEmpty);
    expect(w.all, hasLength(4));
    // Step 6 gets the step-specific MISSING and the step-less ESTIMATED; step 3 only the latter.
    expect(w.forStepIngredient('oil', 6), hasLength(2));
    expect(w.forStepIngredient('oil', 3).single.type, 'ESTIMATED');
  });

  test('a step ingredient without a quantity shows its note', () {
    final step = RecipeStep.fromJson({
      'stepNumber': 1,
      'instruction': 'Trộn',
      'ingredients': [
        {'ingredientName': 'Bột mì', 'quantity': null, 'note': '2 chén'},
        {'ingredientName': 'Đường', 'quantity': 100, 'unitName': 'g', 'note': 'rây mịn'},
        {'ingredientName': 'Muối', 'quantity': null},
      ],
    });
    expect(step.ingredients.map((i) => i.label), ['Bột mì (2 chén)', 'Đường (100 g)', 'Muối']);
  });

  testWidgets('source card shows counts of the sources that occur', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: RecipeSourceCard(summary: RecipeQualitySummary.fromJson(_quality['summary'])!),
          ),
        ),
      ),
    );
    expect(find.text('19/30 mục'), findsOneWidget);
    expect(find.text('11/30 mục'), findsOneWidget);
    expect(find.text('AI ước lượng'), findsNothing);
  });

  test('finds a source by field, ingredient and step, and words it', () {
    final q = RecipeQuality.fromJson(_quality);
    expect(stepInstructionLabel(q.source('STEP_INSTRUCTION', step: 7)), '05:53–06:13 · Giọng nói, Hình ảnh');
    expect(q.source('STEP_INSTRUCTION', step: 6), isNull);
    final amount = q.source('STEP_INGREDIENT_QUANTITY', recipeIngredientId: 'sugar', step: 7);
    expect(sourceValueLabel(amount), '“100g đường” · 05:56 · Giọng nói');
    expect(q.source('INGREDIENT_QUANTITY', recipeIngredientId: 'sugar'), isNull);
    expect(sourceValueLabel(const RecipeQualitySource(field: 'SERVINGS', source: 'ESTIMATED')), 'AI ước lượng');
    // FROM_VIDEO without evidence has nothing worth a line.
    expect(sourceValueLabel(const RecipeQualitySource(field: 'SERVINGS', source: 'FROM_VIDEO')), isNull);
  });

  testWidgets('step source panel opens to show its details', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StepSourcePanel(header: '05:53–06:13 · Giọng nói', details: [('Đường', '“100g đường” · 05:56 · Giọng nói')]),
        ),
      ),
    );
    expect(find.text('Trong video: 05:53–06:13 · Giọng nói'), findsOneWidget);
    expect(find.textContaining('100g đường', findRichText: true), findsNothing);
    await tester.tap(find.text('Trong video: 05:53–06:13 · Giọng nói'));
    await tester.pump();
    expect(find.textContaining('100g đường', findRichText: true), findsOneWidget);
  });

  test('a step-only missing warning is worded from its steps, others keep the BE sentence', () {
    const missing = RecipeQualityWarning(type: 'MISSING', steps: [4, 6], message: 'socola chunk: video không nói rõ lượng ở bước 4, 6.');
    const mismatch = RecipeQualityWarning(type: 'MISMATCH', steps: [2], message: 'Đường: lệch.');
    expect(CompactWarningLine.textOf(missing), 'Chưa rõ lượng dùng ở bước 4, 6');
    expect(CompactWarningLine.textOf(mismatch), 'Đường: lệch.');
  });

  test('time warnings: estimated steps and total mismatch', () {
    final w = RecipeExtractionWarnings(const [
      RecipeQualityWarning(type: 'ESTIMATED', steps: [3, 5], message: 'Thời gian của bước 3, 5 là do AI ước lượng.'),
      RecipeQualityWarning(type: 'MISMATCH', message: 'Video nói tổng 45 phút nhưng các bước cộng lại 50 phút.'),
      RecipeQualityWarning(type: 'ESTIMATED', recipeIngredientId: 'sugar', steps: [2], message: 'Đường: AI.'),
    ], ingredientIds: const {'sugar'});
    expect(w.estimatedTimeSteps, {3, 5});
    expect(w.totalTimeMismatches.single.message, startsWith('Video nói tổng 45'));
  });

  test('ingredient status picks the most urgent state', () {
    const src = RecipeQualitySource(
      field: 'INGREDIENT_QUANTITY', source: 'FROM_VIDEO',
      evidence: [RecipeQualityEvidence(channel: 'SPEECH', at: '01:00', text: '100g')],
    );
    RecipeQualityWarning w(String type) => RecipeQualityWarning(type: type, message: '');
    expect(ingredientStatus([w('MISSING'), w('MISMATCH')], src), IngredientStatus.check);
    expect(ingredientStatus([w('MISSING'), w('ESTIMATED')], src), IngredientStatus.estimated);
    expect(ingredientStatus([w('MISSING')], src), IngredientStatus.unknown);
    expect(ingredientStatus(const [], src), IngredientStatus.source);
    expect(ingredientStatus(const [], const RecipeQualitySource(field: 'INGREDIENT_QUANTITY', source: 'ESTIMATED')),
        IngredientStatus.estimated);
    expect(ingredientStatus(const [], null), isNull);
  });
}
