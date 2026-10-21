import 'comment.dart';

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
  const RecipeIngredient({required this.id, required this.name, required this.quantity, this.productId});

  final String id;
  final String name;
  final String quantity;
  final String? productId;

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      id: json['id'] as String,
      name: json['name'] as String,
      quantity: json['quantity'] as String,
      productId: json['productId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'quantity': quantity, 'productId': productId};
}

class RecipeStep {
  const RecipeStep({required this.stepNumber, required this.instruction, this.imageUrls = const [], this.videoUrl});

  final int stepNumber;
  final String instruction;
  final List<String> imageUrls;
  final String? videoUrl;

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
    );
  }

  Map<String, dynamic> toJson() => {
    'stepNumber': stepNumber,
    'instruction': instruction,
    'imageUrls': imageUrls,
    'videoUrl': videoUrl,
  };
}

/// Domain entity — what the presentation layer reads. [RecipeService] builds
/// this from the data-layer `RecipeModel` and merges in the live bookmark
/// state it owns (the single source of truth for bookmarks).
class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.description,
    required this.difficulty,
    required this.prepTimeMinutes,
    required this.bakeTimeMinutes,
    this.thumbnailUrl,
    this.imageUrls = const [],
    this.videoUrl,
    this.category = '',
    this.bakerStaffId = '',
    this.bakerStaffName = '',
    this.servings = 1,
    this.tools = const [],
    this.ingredients = const [],
    this.steps = const [],
    this.comments = const [],
    this.rating = const Rating(average: 0, count: 0),
    this.isBookmarked = false,
  });

  final String id;
  final String title;
  final String description;
  final RecipeDifficulty difficulty;
  final int prepTimeMinutes;
  final int bakeTimeMinutes;
  final String? thumbnailUrl;

  /// Full image gallery (search's `imageUrls`) — [thumbnailUrl] is just its
  /// first entry, kept separate since list cards only ever show one image.
  final List<String> imageUrls;
  final String? videoUrl;
  final String category;
  final String bakerStaffId;
  final String bakerStaffName;
  final int servings;
  final List<String> tools;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final List<Comment> comments;
  final Rating rating;
  final bool isBookmarked;

  Recipe copyWith({bool? isBookmarked, Rating? rating}) {
    return Recipe(
      id: id,
      title: title,
      description: description,
      difficulty: difficulty,
      prepTimeMinutes: prepTimeMinutes,
      bakeTimeMinutes: bakeTimeMinutes,
      thumbnailUrl: thumbnailUrl,
      imageUrls: imageUrls,
      videoUrl: videoUrl,
      category: category,
      bakerStaffId: bakerStaffId,
      bakerStaffName: bakerStaffName,
      servings: servings,
      tools: tools,
      ingredients: ingredients,
      steps: steps,
      comments: comments,
      rating: rating ?? this.rating,
      isBookmarked: isBookmarked ?? this.isBookmarked,
    );
  }
}
