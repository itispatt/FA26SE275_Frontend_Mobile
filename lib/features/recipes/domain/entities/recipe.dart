import '../../../profile/domain/entities/allergen.dart';
import 'comment.dart';

export '../../../profile/domain/entities/allergen.dart';

enum RecipeDifficulty { easy, medium, hard }

/// Vietnamese display label for [RecipeDifficulty] — the enum values
/// themselves stay in English since they're used for API/logic comparisons.
extension RecipeDifficultyLabel on RecipeDifficulty {
  String get label {
    switch (this) {
      case RecipeDifficulty.easy:
        return 'Dễ';
      case RecipeDifficulty.medium:
        return 'Trung bình';
      case RecipeDifficulty.hard:
        return 'Khó';
    }
  }
}

/// Backend sends the enum name uppercase (`EASY`/`MEDIUM`/`HARD`), unlike the
/// mock data's lowercase `RecipeDifficulty.name`.
RecipeDifficulty recipeDifficultyFromApi(String? value) {
  return RecipeDifficulty.values.firstWhere(
    (d) => d.name.toUpperCase() == value,
    orElse: () => RecipeDifficulty.easy,
  );
}

/// Links to a Product (by id) so the UI can offer "Add to Cart" per
/// ingredient — kept as a bare class (no JSON of its own) since it is never
/// fetched/paginated independently of its parent [Recipe].
class RecipeIngredient {
  const RecipeIngredient({
    required this.id,
    required this.name,
    required this.quantity,
    this.productId,
    this.inCatalog = true,
  });

  final String id;
  final String name;

  /// Amount with its unit ("250 g"); null when unknown (a video extraction
  /// where the video never said how much).
  final String? quantity;
  final String? productId;

  /// False when this line's catalog ingredient is still `AI_GENERATED`
  /// (created by AI video extraction, not yet approved by staff).
  final bool inCatalog;

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      id: json['id'] as String,
      name: json['name'] as String,
      quantity: json['quantity'] as String?,
      productId: json['productId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'quantity': quantity, 'productId': productId};
}

/// An ingredient or tool used within a single [RecipeStep] (the backend's
/// `RecipeStepResponse.ingredients`/`.tools`, each line already carrying its
/// own display name — no further lookup needed).
class RecipeStepItem {
  const RecipeStepItem({
    required this.name,
    required this.quantity,
    this.unit = '',
    this.recipeIngredientId,
    this.inCatalog = true,
    this.note,
  });

  final String name;

  /// Null when the step names the item without an amount (e.g. a video
  /// extraction where the video never said how much).
  final num? quantity;
  final String unit;

  /// Ingredient rows only: the `recipe.ingredients[].id` this line draws from.
  final String? recipeIngredientId;

  /// False when the catalog item is still `AI_GENERATED` (not approved yet).
  final bool inCatalog;

  /// Ingredient rows only: the amount in words ("2 chén") when it has no
  /// [quantity] because the unit couldn't be converted.
  final String? note;

  String get label {
    final q = quantity;
    if (q == null) return note == null ? name : '$name ($note)';
    final qty = q == q.truncate() ? '${q.truncate()}' : '$q';
    return unit.isEmpty ? '$name ($qty)' : '$name ($qty $unit)';
  }
}

class RecipeStep {
  const RecipeStep({
    required this.stepNumber,
    required this.instruction,
    this.imageUrls = const [],
    this.videoUrl,
    this.durationMinutes = 0,
    this.hasDuration = true,
    this.notes,
    this.ingredients = const [],
    this.tools = const [],
  });

  final int stepNumber;
  final String instruction;
  final List<String> imageUrls;
  final String? videoUrl;
  final int durationMinutes;

  /// False when the BE sent `durationMinutes: null` ([durationMinutes] is then 0).
  final bool hasDuration;
  final String? notes;
  final List<RecipeStepItem> ingredients;
  final List<RecipeStepItem> tools;

  /// Convenience for widgets that only show one image (e.g. a list preview).
  String? get imageUrl => imageUrls.isNotEmpty ? imageUrls.first : null;

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    return RecipeStep(
      stepNumber: (json['stepNumber'] as num).toInt(),
      instruction: json['instruction'] as String,
      imageUrls: json['imageUrls'] != null
          ? (json['imageUrls'] as List).map((e) => e as String).toList()
          : [if (json['imageUrl'] != null) json['imageUrl'] as String],
      videoUrl: json['videoUrl'] as String?,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      hasDuration: json['durationMinutes'] != null,
      notes: json['notes'] as String?,
      ingredients: (json['ingredients'] as List? ?? const [])
          .map((e) => _stepItemFromJson(e as Map<String, dynamic>, nameKey: 'ingredientName', statusKey: 'ingredientStatus'))
          .toList(),
      tools: (json['tools'] as List? ?? const [])
          .map((e) => _stepItemFromJson(e as Map<String, dynamic>, nameKey: 'toolName', statusKey: 'toolStatus'))
          .toList(),
    );
  }

  /// Step ingredient rows carry their recipe row's `unitName` (null = no
  /// unit); step tool rows have none.
  static RecipeStepItem _stepItemFromJson(
    Map<String, dynamic> json, {
    required String nameKey,
    required String statusKey,
  }) {
    return RecipeStepItem(
      name: json[nameKey] as String? ?? '',
      quantity: json['quantity'] as num?,
      unit: json['unitName'] as String? ?? '',
      recipeIngredientId: json['recipeIngredientId'] as String?,
      inCatalog: json[statusKey] != 'AI_GENERATED',
      // Only shown in place of a missing amount, so a tool's note is skipped.
      note: json['quantity'] == null && nameKey == 'ingredientName' ? _nonBlank(json['note']) : null,
    );
  }

  static String? _nonBlank(Object? value) {
    final text = value is String ? value.trim() : '';
    return text.isEmpty ? null : text;
  }

  Map<String, dynamic> toJson() => {
    'stepNumber': stepNumber,
    'instruction': instruction,
    'imageUrls': imageUrls,
    'videoUrl': videoUrl,
    'durationMinutes': durationMinutes,
    'notes': notes,
  };
}

/// Backend `VegetarianStatus`, lacto-ovo (eggs and milk allowed). For a recipe
/// it is derived from its ingredients: [vegetarian] only when every one is
/// tagged so, [unknown] while some are untagged — never shown as "không chay".
enum VegetarianStatus {
  vegetarian,
  nonVegetarian,
  unknown;

  /// Null when the payload doesn't carry the field.
  static VegetarianStatus? fromJson(String? value) => switch (value) {
    null => null,
    'VEGETARIAN' => vegetarian,
    'NON_VEGETARIAN' => nonVegetarian,
    _ => unknown,
  };
}

/// Domain entity — what the presentation layer reads. [RecipeService] builds
/// this from the data-layer `RecipeSearchModel` and merges in the live
/// bookmark state it owns (the single source of truth for bookmarks).
class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.difficulty,
    required this.prepTimeMinutes,
    required this.bakeTimeMinutes,
    this.hasPrepTime = true,
    this.hasBakeTime = true,
    this.thumbnailUrl,
    this.imageUrls = const [],
    this.videoUrl,
    this.category = '',
    this.bakerStaffId = '',
    this.bakerStaffName = '',
    this.bakerStaffAvatarUrl,
    this.servings = 1,
    this.tools = const [],
    this.ingredients = const [],
    this.steps = const [],
    this.rating = const Rating(average: 0, count: 0),
    this.isBookmarked = false,
    this.recommId,
    this.isPersonal = false,
    this.uncatalogedTools = const {},
    this.allergens = const [],
    this.myAllergenWarnings = const [],
    this.containsMyAllergens = false,
    this.vegetarianStatus,
  });

  /// Allergens of the recipe's ingredients as tagged by staff — only on the
  /// full detail (`GET /recipes/{id}`). Empty does NOT mean allergen-free:
  /// the tagging may be incomplete.
  final List<Allergen> allergens;

  /// The part of [allergens] the signed-in customer declared (detail only).
  final List<Allergen> myAllergenWarnings;

  /// Search rows' flag for the same thing. Always false without a CUSTOMER
  /// token (guests), so it never means "safe".
  final bool containsMyAllergens;

  /// Whether to warn the customer, from whichever field this payload has.
  bool get hasMyAllergens => containsMyAllergens || myAllergenWarnings.isNotEmpty;

  /// Null when this payload didn't say.
  final VegetarianStatus? vegetarianStatus;

  /// `recipeStatus == PERSONAL` — the customer's own private recipe (e.g.
  /// made by AI video extraction), not a published one. Ratings/comments
  /// and "by baker" attribution don't apply to it.
  final bool isPersonal;

  /// Entries of [tools] the BE couldn't match to the tool catalog
  /// (`toolId == null`), shown with a "not in catalog" hint.
  final Set<String> uncatalogedTools;

  final String id;
  final String title;
  final String description;
  final RecipeDifficulty difficulty;
  final int prepTimeMinutes;
  final int bakeTimeMinutes;

  /// False when the BE sent `prepTimeMinutes` / `cookTimeMinutes` as null
  /// (the int fields are then 0) — shown as "Chưa có".
  final bool hasPrepTime;
  final bool hasBakeTime;
  final String? thumbnailUrl;

  /// Full image gallery (search's `imageUrls`) — [thumbnailUrl] is just its
  /// first entry, kept separate since list cards only ever show one image.
  final List<String> imageUrls;
  final String? videoUrl;

  /// Resolved category *name* (e.g. "Bánh ngọt"), not the raw `categoryId`
  /// the backend returns — [RecipeService] looks it up via
  /// `GET /recipe-categories` before this entity reaches the UI. Empty when
  /// the recipe has no category or the lookup hasn't completed yet.
  final String category;
  final String bakerStaffId;
  final String bakerStaffName;
  final String? bakerStaffAvatarUrl;
  final int servings;
  final List<String> tools;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final Rating rating;
  final bool isBookmarked;

  /// Set when this recipe was sourced from `GET /recommendations/recipes` —
  /// echoed back on a bookmark/rating made from that list so the backend can
  /// attribute the interaction to that recommendation, per
  /// `RecipeRecommendationResponse.recommId`.
  final String? recommId;

  Recipe copyWith({bool? isBookmarked, Rating? rating, String? recommId, String? category}) {
    return Recipe(
      id: id,
      title: title,
      description: description,
      difficulty: difficulty,
      prepTimeMinutes: prepTimeMinutes,
      bakeTimeMinutes: bakeTimeMinutes,
      hasPrepTime: hasPrepTime,
      hasBakeTime: hasBakeTime,
      thumbnailUrl: thumbnailUrl,
      imageUrls: imageUrls,
      videoUrl: videoUrl,
      category: category ?? this.category,
      bakerStaffId: bakerStaffId,
      bakerStaffName: bakerStaffName,
      bakerStaffAvatarUrl: bakerStaffAvatarUrl,
      servings: servings,
      tools: tools,
      ingredients: ingredients,
      steps: steps,
      rating: rating ?? this.rating,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      recommId: recommId ?? this.recommId,
      isPersonal: isPersonal,
      uncatalogedTools: uncatalogedTools,
      allergens: allergens,
      myAllergenWarnings: myAllergenWarnings,
      containsMyAllergens: containsMyAllergens,
      vegetarianStatus: vegetarianStatus,
    );
  }
}
