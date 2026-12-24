/// Data-layer models for `BE`'s `RecipeSuggestionController`
/// (`/api/v1/recipe-suggestions/...`).
library;

import '../../../profile/data/models/allergen_model.dart';
import '../../../profile/domain/entities/allergen.dart';
import '../../domain/entities/recipe.dart' show VegetarianStatus;

/// Most ingredients one `POST /recipe-suggestions` accepts (BE: 1-20).
const maxSuggestionIngredients = 20;

/// Thrown by [RecipeService.recognizeIngredientImage]/[RecipeService.suggestRecipes]
/// in place of a plain `Exception`, so callers can branch UI (which bottom
/// sheet to show) on [code] instead of re-parsing the message text.
class RecipeSuggestionApiException implements Exception {
  const RecipeSuggestionApiException(this.statusCode, this.message, {this.code});

  /// [code] of a recognize request that timed out on the client after the
  /// image was sent: the backend may still have charged for it.
  static const clientTimeout = 'CLIENT_TIMEOUT';

  /// Null for a non-HTTP failure (e.g. no network).
  final int? statusCode;
  final String message;

  /// The backend's error `code`, or [clientTimeout]. Null when neither.
  final String? code;

  @override
  String toString() => message;
}

/// One row of `GET /recipe-suggestions/ingredients`'s result, and of a
/// recognized image ingredient's `candidates` when it couldn't be
/// auto-matched.
class IngredientCandidate {
  const IngredientCandidate({
    required this.ingredientId,
    required this.ingredientName,
    this.matchedName,
    this.similarity = 0,
    this.matchType,
  });

  final String ingredientId;
  final String ingredientName;
  final String? matchedName;

  /// 0-1.
  final double similarity;

  /// `EXACT` | `PARTIAL` | `FUZZY` | null (null when the search had no
  /// keyword).
  final String? matchType;

  factory IngredientCandidate.fromJson(Map<String, dynamic> json) {
    return IngredientCandidate(
      ingredientId: json['ingredientId'] as String,
      ingredientName: json['ingredientName'] as String,
      matchedName: json['matchedName'] as String?,
      similarity: (json['similarity'] as num?)?.toDouble() ?? 0,
      matchType: json['matchType'] as String?,
    );
  }
}

/// One ingredient the AI detected in `POST /recipe-suggestions/images/recognize`.
class RecognizedIngredient {
  const RecognizedIngredient({
    required this.observedName,
    required this.vietnameseName,
    required this.uncertain,
    required this.matched,
    this.ingredientId,
    this.ingredientName,
    this.candidates = const [],
    this.myAllergenWarnings = const [],
    this.notVegetarianWarning = false,
    this.quantity,
    this.unitId,
    this.unitName,
    this.quantityText,
  });

  final String observedName;
  final String vietnameseName;
  final bool uncertain;

  /// true: [ingredientId]/[ingredientName] are the confident match to use
  /// directly. false: offer [candidates] for the user to pick from instead.
  final bool matched;
  final String? ingredientId;
  final String? ingredientName;
  final List<IngredientCandidate> candidates;

  /// The customer's declared allergens in this ingredient (matched rows only).
  final List<Allergen> myAllergenWarnings;

  /// The customer saved a vegetarian diet and this ingredient isn't (matched
  /// rows only).
  final bool notVegetarianWarning;

  /// Only when the AI counted it or read it on a label — never eyeballed, so
  /// usually all null. [unitId]/[unitName] are null when the unit didn't
  /// match the catalog; [quantityText] then keeps the raw words ("3 muỗng").
  final double? quantity;
  final String? unitId;
  final String? unitName;
  final String? quantityText;

  factory RecognizedIngredient.fromJson(Map<String, dynamic> json) {
    return RecognizedIngredient(
      observedName: json['observedName'] as String? ?? '',
      vietnameseName: json['vietnameseName'] as String? ?? '',
      uncertain: json['uncertain'] as bool? ?? false,
      matched: json['matched'] as bool? ?? false,
      ingredientId: json['ingredientId'] as String?,
      ingredientName: json['ingredientName'] as String?,
      candidates: (json['candidates'] as List? ?? const [])
          .map((e) => IngredientCandidate.fromJson(e as Map<String, dynamic>))
          .toList(),
      myAllergenWarnings: allergenListFromJson(json['myAllergenWarnings']),
      notVegetarianWarning: json['notVegetarianWarning'] as bool? ?? false,
      quantity: (json['quantity'] as num?)?.toDouble(),
      unitId: json['unitId'] as String?,
      unitName: json['unitName'] as String?,
      quantityText: json['quantityText'] as String?,
    );
  }

  /// [SelectedIngredient] for [id]/[name] (this row's match or a picked
  /// candidate), carrying the amount read from the photo.
  SelectedIngredient toSelected(String id, String name) {
    return SelectedIngredient(
      id: id,
      name: name,
      quantity: quantity,
      unitId: unitId,
      unitName: unitName,
      quantityHint: quantity != null && unitId == null ? quantityText : null,
    );
  }
}

/// A published measurement unit (`GET /units`), for the amount pickers.
class MeasurementUnitOption {
  const MeasurementUnitOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// `POST /recipe-suggestions/images/recognize`'s response `data`.
class IngredientImageRecognitionResult {
  const IngredientImageRecognitionResult({
    required this.remainingDailyQuota,
    required this.pointsCharged,
    required this.pointsBalance,
    required this.ingredients,
  });

  final int remainingDailyQuota;
  final int pointsCharged;
  final int pointsBalance;
  final List<RecognizedIngredient> ingredients;

  factory IngredientImageRecognitionResult.fromJson(Map<String, dynamic> json) {
    return IngredientImageRecognitionResult(
      remainingDailyQuota: (json['remainingDailyQuota'] as num?)?.toInt() ?? 0,
      pointsCharged: (json['pointsCharged'] as num?)?.toInt() ?? 0,
      pointsBalance: (json['pointsBalance'] as num?)?.toInt() ?? 0,
      ingredients: (json['ingredients'] as List? ?? const [])
          .map((e) => RecognizedIngredient.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// An ingredient the user has picked (by autocomplete, or resolved from a
/// photo), carried between the ingredient/camera screens and sent to
/// `POST /recipe-suggestions`, optionally with the amount the user has.
///
/// Equality is by [id] only, so a list never holds the same ingredient twice
/// (the BE rejects duplicate ids in the `ingredients` form).
class SelectedIngredient {
  const SelectedIngredient({
    required this.id,
    required this.name,
    this.quantity,
    this.unitId,
    this.unitName,
    this.quantityHint,
  });

  final String id;
  final String name;

  /// Sent only together: the BE wants both or neither.
  final double? quantity;
  final String? unitId;
  final String? unitName;

  /// Raw amount words from a photo whose unit didn't match the catalog
  /// ("3 muỗng canh"), shown as a hint while the customer picks a unit.
  final String? quantityHint;

  bool get hasAmount => quantity != null && quantity! > 0 && unitId != null;

  /// Same ingredient with a new amount; pass nulls to clear it.
  SelectedIngredient withAmount({required double? quantity, required String? unitId, required String? unitName}) {
    return SelectedIngredient(
      id: id,
      name: name,
      quantity: quantity,
      unitId: unitId,
      unitName: unitName,
      quantityHint: quantityHint,
    );
  }

  /// One `ingredients[]` row of `POST /recipe-suggestions`.
  Map<String, dynamic> toRequestJson() => {
    'ingredientId': id,
    'quantity': hasAmount ? quantity : null,
    'unitId': hasAmount ? unitId : null,
  };

  /// [current] followed by the new ids of [added]. For an id in both, the
  /// entry with an amount wins (a photo can bring the amount for an
  /// ingredient already picked by hand).
  static List<SelectedIngredient> merge(List<SelectedIngredient> current, Iterable<SelectedIngredient> added) {
    final byId = <String, SelectedIngredient>{for (final i in current) i.id: i};
    for (final i in added) {
      final existing = byId[i.id];
      if (existing == null || (existing.quantity == null && i.quantity != null)) {
        byId[i.id] = i;
      }
    }
    return byId.values.toList();
  }

  @override
  bool operator ==(Object other) => other is SelectedIngredient && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// `IngredientCheck.status` — how the customer's amount compares with what
/// the recipe needs.
enum IngredientCheckStatus {
  enough,
  notEnough,

  /// The customer has it, but an amount is missing on either side or the
  /// units can't be compared (e.g. g vs ml). In
  /// [SuggestedRecipeMatch.fulfillment] a missing amount counts as enough (1),
  /// an amount sent in a unit that can't be compared counts as half (0.5).
  unknownQuantity,
  missing;

  static IngredientCheckStatus fromJson(String? value) => switch (value) {
    'ENOUGH' => enough,
    'NOT_ENOUGH' => notEnough,
    'UNKNOWN_QUANTITY' => unknownQuantity,
    _ => missing,
  };
}

/// One recipe ingredient in a suggestion. Quantities are in the recipe's
/// unit ([unitName]); available/shortage are null unless comparable.
class IngredientCheck {
  const IngredientCheck({
    required this.ingredientId,
    required this.ingredientName,
    required this.status,
    this.requiredQuantity,
    this.availableQuantity,
    this.shortageQuantity,
    this.unitName,
  });

  final String ingredientId;
  final String ingredientName;
  final IngredientCheckStatus status;
  final double? requiredQuantity;
  final double? availableQuantity;
  final double? shortageQuantity;
  final String? unitName;

  factory IngredientCheck.fromJson(Map<String, dynamic> json) {
    return IngredientCheck(
      ingredientId: json['ingredientId'] as String? ?? '',
      ingredientName: json['ingredientName'] as String? ?? '',
      status: IngredientCheckStatus.fromJson(json['status'] as String?),
      requiredQuantity: (json['requiredQuantity'] as num?)?.toDouble(),
      availableQuantity: (json['availableQuantity'] as num?)?.toDouble(),
      shortageQuantity: (json['shortageQuantity'] as num?)?.toDouble(),
      unitName: json['unitName'] as String?,
    );
  }
}

/// One entry of `POST /recipe-suggestions`'s `recipes` array — intentionally
/// not merged into [Recipe]: it only carries the match math, not the recipe's
/// full catalog data (that's fetched separately via `RecipeService.getById`).
class SuggestedRecipeMatch {
  const SuggestedRecipeMatch({
    required this.recipeId,
    required this.title,
    required this.matchedIngredientCount,
    required this.totalIngredientCount,
    required this.coverage,
    required this.matchedIngredients,
    required this.missingIngredients,
    double? fulfillment,
    this.batchRatio,
    this.servings,
    this.possibleServings,
    this.myAllergenWarnings = const [],
    this.ingredients = const [],
  }) : fulfillment = fulfillment ?? coverage;

  final String recipeId;
  final String title;
  final int matchedIngredientCount;
  final int totalIngredientCount;

  /// 0-1, matched ingredient *types* over the recipe's total.
  final double coverage;

  /// 0-1, like [coverage] but weighted by amount (have / need per
  /// ingredient). Equals [coverage] when no amount was sent; an ingredient
  /// without an amount counts as enough, so 1 isn't proof of enough, and one
  /// whose unit can't be compared with the recipe's counts as half.
  final double fulfillment;
  final List<String> matchedIngredients;
  final List<String> missingIngredients;

  /// How many times the recipe can be made; null when nothing could be
  /// compared or an ingredient is missing.
  final double? batchRatio;
  final int? servings;

  /// `servings × batchRatio`, null under the same conditions — then hidden,
  /// never shown as 0.
  final double? possibleServings;

  /// Warning only: suggestions don't hide recipes with the customer's allergens.
  final List<Allergen> myAllergenWarnings;
  final List<IngredientCheck> ingredients;

  factory SuggestedRecipeMatch.fromJson(Map<String, dynamic> json) {
    return SuggestedRecipeMatch(
      recipeId: json['recipeId'] as String,
      title: json['title'] as String? ?? '',
      matchedIngredientCount: (json['matchedIngredientCount'] as num?)?.toInt() ?? 0,
      totalIngredientCount: (json['totalIngredientCount'] as num?)?.toInt() ?? 0,
      coverage: (json['coverage'] as num?)?.toDouble() ?? 0,
      matchedIngredients: (json['matchedIngredients'] as List? ?? const []).map((e) => e as String).toList(),
      missingIngredients: (json['missingIngredients'] as List? ?? const []).map((e) => e as String).toList(),
      fulfillment: (json['fulfillment'] as num?)?.toDouble(),
      batchRatio: (json['batchRatio'] as num?)?.toDouble(),
      servings: (json['servings'] as num?)?.toInt(),
      possibleServings: (json['possibleServings'] as num?)?.toDouble(),
      myAllergenWarnings: allergenListFromJson(json['myAllergenWarnings']),
      ingredients: (json['ingredients'] as List? ?? const [])
          .map((e) => IngredientCheck.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// `POST /recipe-suggestions`'s response `data`.
class RecipeSuggestionResult {
  const RecipeSuggestionResult({
    required this.selectedIngredients,
    required this.recipes,
    required this.warnings,
    this.selectedAllergyWarnings = const {},
    this.vegetarianOnly = false,
    this.nonVegetarianIngredientIds = const {},
  });

  final List<SelectedIngredient> selectedIngredients;

  /// Already sorted by the backend (fulfillment, then coverage) — not
  /// re-sorted on the client.
  final List<SuggestedRecipeMatch> recipes;
  final List<String> warnings;

  /// The customer's declared allergens per selected ingredient id; ingredients
  /// without any are left out.
  final Map<String, List<Allergen>> selectedAllergyWarnings;

  /// The mode the backend actually applied: the one sent, or the customer's
  /// saved diet when none was.
  final bool vegetarianOnly;

  /// Selected ingredients tagged not vegetarian, which no vegetarian recipe
  /// can use.
  final Set<String> nonVegetarianIngredientIds;

  factory RecipeSuggestionResult.fromJson(Map<String, dynamic> json) {
    return RecipeSuggestionResult(
      selectedIngredients: (json['selectedIngredients'] as List? ?? const [])
          .map((e) => SelectedIngredient(
                id: (e as Map<String, dynamic>)['ingredientId'] as String,
                name: e['ingredientName'] as String? ?? '',
                quantity: (e['quantity'] as num?)?.toDouble(),
                unitId: e['unitId'] as String?,
                unitName: e['unitName'] as String?,
              ))
          .toList(),
      recipes: (json['recipes'] as List? ?? const [])
          .map((e) => SuggestedRecipeMatch.fromJson(e as Map<String, dynamic>))
          .toList(),
      warnings: (json['warnings'] as List? ?? const []).map((e) => e as String).toList(),
      selectedAllergyWarnings: {
        for (final e in (json['selectedIngredients'] as List? ?? const []).cast<Map<String, dynamic>>())
          if ((e['myAllergenWarnings'] as List? ?? const []).isNotEmpty)
            e['ingredientId'] as String: allergenListFromJson(e['myAllergenWarnings']),
      },
      vegetarianOnly: json['vegetarianOnly'] as bool? ?? false,
      nonVegetarianIngredientIds: {
        for (final e in (json['selectedIngredients'] as List? ?? const []).cast<Map<String, dynamic>>())
          if (VegetarianStatus.fromJson(e['vegetarianStatus'] as String?) == VegetarianStatus.nonVegetarian)
            e['ingredientId'] as String,
      },
    );
  }
}
