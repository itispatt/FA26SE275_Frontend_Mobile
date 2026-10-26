import '../../domain/entities/recipe.dart';

/// Data-layer model for `GET /api/v1/recipes/search`'s `RecipeResponse` shape
/// — distinct from [RecipeModel] since the real backend's fields (uppercase
/// difficulty, `categoryId`, `cookTimeMinutes`, `imageUrls`, ...) don't match
/// the mock catalog's shape. Maps to the same domain [Recipe] entity so the
/// UI doesn't need to know which source a recipe came from.
class RecipeSearchModel {
  const RecipeSearchModel({
    required this.id,
    required this.userId,
    this.categoryId,
    required this.title,
    required this.description,
    this.imageUrls = const [],
    this.videoUrl,
    required this.difficulty,
    required this.prepTimeMinutes,
    required this.cookTimeMinutes,
    required this.servings,
    this.tools = const [],
    this.ingredients = const [],
    this.steps = const [],
  });

  final String id;
  final String userId;
  final String? categoryId;
  final String title;
  final String description;
  final List<String> imageUrls;
  final String? videoUrl;
  final RecipeDifficulty difficulty;
  final int prepTimeMinutes;
  final int cookTimeMinutes;
  final int servings;
  final List<String> tools;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;

  factory RecipeSearchModel.fromJson(Map<String, dynamic> json) {
    return RecipeSearchModel(
      id: json['id'] as String,
      userId: json['userId'] as String,
      categoryId: json['categoryId'] as String?,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      imageUrls: (json['imageUrls'] as List? ?? const []).map((e) => e as String).toList(),
      videoUrl: json['videoUrl'] as String?,
      difficulty: recipeDifficultyFromApi(json['difficulty'] as String?),
      prepTimeMinutes: (json['prepTimeMinutes'] as num?)?.toInt() ?? 0,
      cookTimeMinutes: (json['cookTimeMinutes'] as num?)?.toInt() ?? 0,
      servings: (json['servings'] as num?)?.toInt() ?? 1,
      tools: (json['tools'] as List? ?? const [])
          .map((e) => (e as Map<String, dynamic>)['name'] as String? ?? '')
          .where((name) => name.isNotEmpty)
          .toList(),
      ingredients: (json['ingredients'] as List? ?? const [])
          .map((e) => _ingredientFromJson(e as Map<String, dynamic>))
          .toList(),
      steps: (json['steps'] as List? ?? const [])
          .map((e) => _stepFromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static RecipeIngredient _ingredientFromJson(Map<String, dynamic> json) {
    final quantity = json['quantity'];
    final unit = json['unit'] as String? ?? '';
    return RecipeIngredient(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      quantity: unit.isEmpty ? '$quantity' : '$quantity $unit',
    );
  }

  static RecipeStep _stepFromJson(Map<String, dynamic> json) {
    return RecipeStep(
      stepNumber: (json['stepNumber'] as num?)?.toInt() ?? 0,
      instruction: json['instruction'] as String? ?? '',
      imageUrls: (json['imageUrls'] as List? ?? const []).map((e) => e as String).toList(),
    );
  }

  Recipe toEntity({bool isBookmarked = false}) {
    return Recipe(
      id: id,
      title: title,
      description: description,
      difficulty: difficulty,
      prepTimeMinutes: prepTimeMinutes,
      bakeTimeMinutes: cookTimeMinutes,
      thumbnailUrl: imageUrls.isNotEmpty ? imageUrls.first : null,
      imageUrls: imageUrls,
      videoUrl: videoUrl,
      category: categoryId ?? '',
      bakerStaffId: userId,
      servings: servings,
      tools: tools,
      ingredients: ingredients,
      steps: steps,
      isBookmarked: isBookmarked,
    );
  }
}
