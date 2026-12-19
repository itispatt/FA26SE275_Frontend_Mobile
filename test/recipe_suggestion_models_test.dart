import 'package:fa26se275_mobile/core/utils/quantity_utils.dart';
import 'package:fa26se275_mobile/features/recipes/data/models/recipe_suggestion_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SelectedIngredient', () {
    test('sends quantity and unit only together', () {
      const full = SelectedIngredient(id: 'a', name: 'Bột', quantity: 0.2, unitId: 'kg', unitName: 'kg');
      const noUnit = SelectedIngredient(id: 'b', name: 'Trứng', quantity: 3);
      const none = SelectedIngredient(id: 'c', name: 'Đường');

      expect(full.toRequestJson(), {'ingredientId': 'a', 'quantity': 0.2, 'unitId': 'kg'});
      expect(noUnit.toRequestJson(), {'ingredientId': 'b', 'quantity': null, 'unitId': null});
      expect(none.toRequestJson(), {'ingredientId': 'c', 'quantity': null, 'unitId': null});
    });

    test('merge keeps one entry per id, preferring the one with an amount', () {
      const manual = SelectedIngredient(id: 'a', name: 'Bột');
      const fromPhoto = SelectedIngredient(id: 'a', name: 'Bột mì', quantity: 500, unitId: 'g', unitName: 'g');
      const other = SelectedIngredient(id: 'b', name: 'Trứng');

      final merged = SelectedIngredient.merge([manual, other], [fromPhoto]);

      expect(merged.map((i) => i.id), ['a', 'b']);
      expect(merged.first.quantity, 500);
      // An existing amount isn't overwritten by a later pick without one.
      expect(SelectedIngredient.merge([fromPhoto], [manual]).single.quantity, 500);
    });
  });

  test('RecognizedIngredient keeps the raw amount words only when the unit did not match', () {
    final item = RecognizedIngredient.fromJson({
      'observedName': 'butter',
      'vietnameseName': 'bơ',
      'uncertain': false,
      'matched': true,
      'ingredientId': 'x',
      'ingredientName': 'Bơ',
      'quantity': 3,
      'unitId': null,
      'unitName': null,
      'quantityText': '3 muỗng canh',
    });

    final selected = item.toSelected('x', 'Bơ');
    expect(selected.quantity, 3);
    expect(selected.hasAmount, isFalse);
    expect(selected.quantityHint, '3 muỗng canh');
  });

  test('SuggestedRecipeMatch parses checks and keeps null servings null', () {
    final match = SuggestedRecipeMatch.fromJson({
      'recipeId': 'r',
      'title': 'Bánh',
      'matchedIngredientCount': 1,
      'totalIngredientCount': 2,
      'coverage': 0.5,
      'fulfillment': 0.2,
      'batchRatio': null,
      'possibleServings': null,
      'ingredients': [
        {
          'ingredientId': 'a',
          'ingredientName': 'Bột mì',
          'status': 'NOT_ENOUGH',
          'requiredQuantity': 500,
          'availableQuantity': 200,
          'shortageQuantity': 300,
          'unitName': 'g',
        },
        {'ingredientId': 'b', 'ingredientName': 'Trứng', 'status': 'MISSING'},
      ],
    });

    expect(match.fulfillment, 0.2);
    expect(match.possibleServings, isNull);
    expect(match.ingredients.map((c) => c.status), [IngredientCheckStatus.notEnough, IngredientCheckStatus.missing]);
    expect(match.ingredients.first.shortageQuantity, 300);
  });

  test('RecipeSuggestionResult reports the applied vegetarian mode and the non-vegetarian picks', () {
    final result = RecipeSuggestionResult.fromJson({
      'selectedIngredients': [
        {'ingredientId': 'a', 'ingredientName': 'Bột mì', 'vegetarianStatus': 'VEGETARIAN'},
        {'ingredientId': 'b', 'ingredientName': 'Gelatin', 'vegetarianStatus': 'NON_VEGETARIAN'},
        {'ingredientId': 'c', 'ingredientName': 'Bơ', 'vegetarianStatus': 'UNKNOWN'},
      ],
      'recipes': [],
      'vegetarianOnly': true,
    });

    expect(result.vegetarianOnly, isTrue);
    expect(result.nonVegetarianIngredientIds, {'b'});
  });

  test('vegetarian fields default to off for an older BE', () {
    final result = RecipeSuggestionResult.fromJson({
      'selectedIngredients': [
        {'ingredientId': 'a', 'ingredientName': 'Bột mì'},
      ],
    });

    expect(result.vegetarianOnly, isFalse);
    expect(result.nonVegetarianIngredientIds, isEmpty);
    expect(RecognizedIngredient.fromJson({'matched': true}).notVegetarianWarning, isFalse);
  });

  test('fulfillment falls back to coverage for an older BE', () {
    final match = SuggestedRecipeMatch.fromJson({'recipeId': 'r', 'coverage': 0.75});
    expect(match.fulfillment, 0.75);
  });

  test('quantity formatting and parsing', () {
    expect(formatQuantity(500.0), '500');
    expect(formatQuantity(0.25), '0.25');
    expect(formatQuantity(1.3333), '1.333');
    expect(formatQuantity(0.004), '0.004');
    expect(formatQuantity(1.3333, decimals: 2), '1.33');
    expect(formatQuantity(1.5), '1.5');
    expect(formatAmount(300, 'g'), '300 g');
    expect(parseQuantity(' 0,5 '), 0.5);
    expect(parseQuantity(''), isNull);
    expect(parseQuantity('abc'), isNull);
  });
}
