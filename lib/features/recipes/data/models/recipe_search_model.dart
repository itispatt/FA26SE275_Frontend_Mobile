import '../../../profile/data/models/allergen_model.dart';
import '../../domain/entities/comment.dart';
import '../../domain/entities/recipe.dart';

/// Data-layer model for the backend's `RecipeResponse` (`GET /recipes/{id}`,
/// video extraction) and `RecipeSummaryResponse` (`GET /recipes/search`,
/// which has no tools/ingredients/steps — those lists then stay empty).
/// Maps to the domain [Recipe] entity.
class RecipeSearchModel {
  const RecipeSearchModel({
    required this.id,
    required this.userId,
    this.userFullName,
    this.userAvatarUrl,
    this.categoryId,
    required this.title,
    required this.description,
    this.imageUrls = const [],
    this.videoUrl,
    required this.difficulty,
    required this.prepTimeMinutes,
    required this.cookTimeMinutes,
    this.hasPrepTime = true,
    this.hasCookTime = true,
    required this.servings,
    this.tools = const [],
    this.ingredients = const [],
    this.steps = const [],
    this.averageRating = 0,
    this.ratingCount = 0,
    this.recipeStatus,
    this.uncatalogedTools = const {},
    this.allergens = const [],
    this.myAllergenWarnings = const [],
    this.containsMyAllergens = false,
    this.vegetarianStatus,
  });

  /// `RecipeResponse.allergens` / `.myAllergenWarnings` (detail only, omitted
  /// when null) and `RecipeSummaryResponse.containsMyAllergens` (search only).
  final List<Allergen> allergens;
  final List<Allergen> myAllergenWarnings;
  final bool containsMyAllergens;

  /// On both search rows and the full detail.
  final VegetarianStatus? vegetarianStatus;

  /// `PUBLISHED` / `PERSONAL` / `DRAFT` ...
  final String? recipeStatus;

  /// Tool labels whose catalog entry is still `AI_GENERATED` (created by
  /// video extraction, not yet approved by staff).
  final Set<String> uncatalogedTools;

  /// Backend's denormalized `RecipeResponse.averageRating` / `.ratingCount`.
  final double averageRating;
  final int ratingCount;

  final String id;
  final String userId;

  /// From the backend's nested `user` summary (`RecipeResponse.user.fullName`
  /// / `.avatarUrl`) — null on older cached payloads or if the backend
  /// omitted it.
  final String? userFullName;
  final String? userAvatarUrl;
  final String? categoryId;
  final String title;
  final String description;
  final List<String> imageUrls;
  final String? videoUrl;
  final RecipeDifficulty difficulty;
  final int prepTimeMinutes;
  final int cookTimeMinutes;
  final bool hasPrepTime;
  final bool hasCookTime;
  final int servings;
  final List<String> tools;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;

  factory RecipeSearchModel.fromJson(Map<String, dynamic> json) {
    final toolRows = (json['tools'] as List? ?? const []).cast<Map<String, dynamic>>();
    return RecipeSearchModel(
      id: json['id'] as String,
      // Lenient: the video-extraction response isn't guaranteed to echo it.
      userId: json['userId'] as String? ?? '',
      recipeStatus: json['recipeStatus'] as String?,
      uncatalogedTools: {
        for (final t in toolRows)
          if (_isUnapproved(t['toolStatus']) && _toolLabelFromJson(t).isNotEmpty) _toolLabelFromJson(t),
      },
      userFullName: (json['user'] as Map<String, dynamic>?)?['fullName'] as String?,
      userAvatarUrl: (json['user'] as Map<String, dynamic>?)?['avatarUrl'] as String?,
      categoryId: json['categoryId'] as String?,
      title: json['title'] as String,
      description: json['description'] as String? ?? '',
      imageUrls: (json['imageUrls'] as List? ?? const []).map((e) => e as String).toList(),
      videoUrl: json['videoUrl'] as String?,
      difficulty: recipeDifficultyFromApi(json['difficulty'] as String?),
      prepTimeMinutes: (json['prepTimeMinutes'] as num?)?.toInt() ?? 0,
      cookTimeMinutes: (json['cookTimeMinutes'] as num?)?.toInt() ?? 0,
      hasPrepTime: json['prepTimeMinutes'] != null,
      hasCookTime: json['cookTimeMinutes'] != null,
      servings: (json['servings'] as num?)?.toInt() ?? 1,
      averageRating: (json['averageRating'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      tools: toolRows.map(_toolLabelFromJson).where((name) => name.isNotEmpty).toList(),
      ingredients: (json['ingredients'] as List? ?? const [])
          .map((e) => _ingredientFromJson(e as Map<String, dynamic>))
          .toList(),
      steps: (json['steps'] as List? ?? const [])
          .map((e) => RecipeStep.fromJson(e as Map<String, dynamic>))
          .toList(),
      allergens: allergenListFromJson(json['allergens']),
      myAllergenWarnings: allergenListFromJson(json['myAllergenWarnings']),
      containsMyAllergens: json['containsMyAllergens'] as bool? ?? false,
      vegetarianStatus: VegetarianStatus.fromJson(json['vegetarianStatus'] as String?),
    );
  }

  /// A recipe-level tool is just `{name, quantity}` — append the quantity
  /// only when it's more than the implicit "one", matching how the
  /// baker-staff web dashboard shows it (`name (x2)`).
  static String _toolLabelFromJson(Map<String, dynamic> json) {
    final name = json['toolName'] as String? ?? '';
    if (name.isEmpty) return '';
    final quantity = (json['quantity'] as num?)?.toDouble() ?? 1;
    return quantity == 1 ? name : '$name (x${quantity.toStringAsFixed(quantity == quantity.roundToDouble() ? 0 : 1)})';
  }

  /// `CatalogStatus.AI_GENERATED` — the row's catalog item was created by
  /// video extraction and hasn't been approved by staff yet.
  static bool _isUnapproved(Object? status) => status == 'AI_GENERATED';

  /// `id` here is the recipe-ingredient ROW id (not the catalog id, which is
  /// `ingredientId`) — only used as a display key on mobile. The unit is
  /// `unitName` (null when the row has no unit).
  static RecipeIngredient _ingredientFromJson(Map<String, dynamic> json) {
    final raw = json['quantity'];
    // 250.0 -> "250", 0.5 -> "0.5" (only keep decimals when really fractional).
    // A video extraction may not know the amount (null) — show "-" instead
    // of "null" / "null giọt".
    final unit = json['unitName'] as String? ?? '';
    final String quantityLabel;
    if (raw == null) {
      quantityLabel = '-';
    } else {
      final quantity = raw is num && raw == raw.truncate() ? raw.truncate().toString() : raw.toString();
      quantityLabel = unit.isEmpty ? quantity : '$quantity $unit';
    }
    return RecipeIngredient(
      id: json['id'] as String,
      name: json['ingredientName'] as String? ?? '',
      quantity: quantityLabel,
      inCatalog: !_isUnapproved(json['ingredientStatus']),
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
      hasPrepTime: hasPrepTime,
      hasBakeTime: hasCookTime,
      thumbnailUrl: imageUrls.isNotEmpty ? imageUrls.first : null,
      imageUrls: imageUrls,
      videoUrl: videoUrl,
      category: categoryId ?? '',
      bakerStaffId: userId,
      bakerStaffName: userFullName ?? '',
      bakerStaffAvatarUrl: userAvatarUrl,
      servings: servings,
      tools: tools,
      ingredients: ingredients,
      steps: steps,
      rating: Rating(average: averageRating, count: ratingCount),
      isBookmarked: isBookmarked,
      isPersonal: recipeStatus == 'PERSONAL',
      uncatalogedTools: uncatalogedTools,
      allergens: allergens,
      myAllergenWarnings: myAllergenWarnings,
      containsMyAllergens: containsMyAllergens,
      vegetarianStatus: vegetarianStatus,
    );
  }
}
