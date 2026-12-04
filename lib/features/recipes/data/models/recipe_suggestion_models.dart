/// Data-layer models for `BE`'s `RecipeSuggestionController`
/// (`/api/v1/recipe-suggestions/...`).

/// Thrown by [RecipeService.recognizeIngredientImage]/[RecipeService.suggestRecipes]
/// in place of a plain `Exception`, so callers can branch UI (which bottom
/// sheet to show) on [statusCode] instead of re-parsing the message text.
class RecipeSuggestionApiException implements Exception {
  const RecipeSuggestionApiException(this.statusCode, this.message);

  /// Null for a non-HTTP failure (e.g. no network).
  final int? statusCode;
  final String message;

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
    );
  }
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
/// `POST /recipe-suggestions` as an id.
class SelectedIngredient {
  const SelectedIngredient({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) => other is SelectedIngredient && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One entry of `POST /recipe-suggestions`'s `recipes` array — intentionally
/// not merged into [Recipe]: it only carries coverage math, not the recipe's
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
  });

  final String recipeId;
  final String title;
  final int matchedIngredientCount;
  final int totalIngredientCount;

  /// 0-1, matched ingredient *types* over the recipe's total.
  final double coverage;
  final List<String> matchedIngredients;
  final List<String> missingIngredients;

  factory SuggestedRecipeMatch.fromJson(Map<String, dynamic> json) {
    return SuggestedRecipeMatch(
      recipeId: json['recipeId'] as String,
      title: json['title'] as String? ?? '',
      matchedIngredientCount: (json['matchedIngredientCount'] as num?)?.toInt() ?? 0,
      totalIngredientCount: (json['totalIngredientCount'] as num?)?.toInt() ?? 0,
      coverage: (json['coverage'] as num?)?.toDouble() ?? 0,
      matchedIngredients: (json['matchedIngredients'] as List? ?? const []).map((e) => e as String).toList(),
      missingIngredients: (json['missingIngredients'] as List? ?? const []).map((e) => e as String).toList(),
    );
  }
}

/// `POST /recipe-suggestions`'s response `data`.
class RecipeSuggestionResult {
  const RecipeSuggestionResult({
    required this.selectedIngredients,
    required this.recipes,
    required this.warnings,
  });

  final List<SelectedIngredient> selectedIngredients;

  /// Already sorted by [SuggestedRecipeMatch.coverage] descending by the
  /// backend.
  final List<SuggestedRecipeMatch> recipes;
  final List<String> warnings;

  factory RecipeSuggestionResult.fromJson(Map<String, dynamic> json) {
    return RecipeSuggestionResult(
      selectedIngredients: (json['selectedIngredients'] as List? ?? const [])
          .map((e) => SelectedIngredient(
                id: (e as Map<String, dynamic>)['ingredientId'] as String,
                name: e['ingredientName'] as String? ?? '',
              ))
          .toList(),
      recipes: (json['recipes'] as List? ?? const [])
          .map((e) => SuggestedRecipeMatch.fromJson(e as Map<String, dynamic>))
          .toList(),
      warnings: (json['warnings'] as List? ?? const []).map((e) => e as String).toList(),
    );
  }
}
