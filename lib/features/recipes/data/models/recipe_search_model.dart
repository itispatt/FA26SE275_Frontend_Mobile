import '../../domain/entities/comment.dart';
import '../../domain/entities/recipe.dart';

/// Data-layer model for `GET /api/v1/recipes/search`'s `RecipeResponse`
/// shape — the real backend's fields (uppercase difficulty, `categoryId`,
/// `cookTimeMinutes`, `imageUrls`, ...). Maps to the domain [Recipe] entity.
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
    required this.servings,
    this.tools = const [],
    this.ingredients = const [],
    this.steps = const [],
    this.averageRating = 0,
    this.ratingCount = 0,
    this.recipeStatus,
    this.uncatalogedTools = const {},
  });

  /// `PUBLISHED` / `PERSONAL` / `DRAFT` ...
  final String? recipeStatus;

  /// Tool labels whose row has `toolId == null` (not matched to the catalog).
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
          if (t['toolId'] == null && _toolLabelFromJson(t).isNotEmpty) _toolLabelFromJson(t),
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
    );
  }

  /// A recipe-level tool is just `{name, quantity}` — append the quantity
  /// only when it's more than the implicit "one", matching how the
  /// baker-staff web dashboard shows it (`name (x2)`).
  static String _toolLabelFromJson(Map<String, dynamic> json) {
    final name = _displayName(json, 'toolName');
    if (name.isEmpty) return '';
    final quantity = (json['quantity'] as num?)?.toDouble() ?? 1;
    return quantity == 1 ? name : '$name (x${quantity.toStringAsFixed(quantity == quantity.roundToDouble() ? 0 : 1)})';
  }

  /// `RecipeIngredientItemResponse.ingredientName` / `RecipeToolItemResponse.toolName`
  /// is the catalog name ([nameKey]); fall back to `rawName` (as typed on the
  /// recipe) when it's blank.
  static String _displayName(Map<String, dynamic> json, String nameKey) {
    final name = json[nameKey] as String? ?? '';
    return name.isNotEmpty ? name : (json['rawName'] as String? ?? '');
  }

  /// `id` here is the recipe-ingredient ROW id (not the catalog id, which is
  /// `ingredientId`) — only used as a display key on mobile.
  static RecipeIngredient _ingredientFromJson(Map<String, dynamic> json) {
    final quantity = json['quantity'];
    final unit = json['unit'] as String? ?? '';
    return RecipeIngredient(
      id: json['id'] as String,
      name: _displayName(json, 'ingredientName'),
      quantity: unit.isEmpty ? '$quantity' : '$quantity $unit',
      inCatalog: json['ingredientId'] != null,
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
    );
  }
}
