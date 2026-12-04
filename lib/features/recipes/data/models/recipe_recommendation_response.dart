import '../../domain/entities/recipe.dart';

/// One entry of `GET /api/v1/recommendations/recipes`'s `recipes` array.
class RecipeRecommendationItem {
  const RecipeRecommendationItem({required this.recipe, required this.score, required this.reasons});

  final Recipe recipe;

  /// 0-1.
  final double score;

  /// 1-2 short reasons the recipe was recommended.
  final List<String> reasons;
}

/// Data-layer model for `RecipeRecommendationResponse` (CUSTOMER only,
/// `recommendation/controller/RecipeRecommendationController.java`).
class RecipeRecommendationResponse {
  const RecipeRecommendationResponse({required this.modelVersion, required this.recommId, required this.recipes});

  /// null = currently using the default feature weights.
  final int? modelVersion;

  /// Echo back on a bookmark/rating made from this list, for attribution —
  /// see [Recipe.recommId].
  final String recommId;

  final List<RecipeRecommendationItem> recipes;
}
