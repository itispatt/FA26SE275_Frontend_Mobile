import 'comment.dart';

enum RecipeDifficulty { easy, medium, hard }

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
  const RecipeStep({required this.stepNumber, required this.instruction, this.imageUrl, this.videoUrl});

  final int stepNumber;
  final String instruction;
  final String? imageUrl;
  final String? videoUrl;

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    return RecipeStep(
      stepNumber: (json['stepNumber'] as num).toInt(),
      instruction: json['instruction'] as String,
      imageUrl: json['imageUrl'] as String?,
      videoUrl: json['videoUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'stepNumber': stepNumber,
    'instruction': instruction,
    'imageUrl': imageUrl,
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

  Recipe copyWith({bool? isBookmarked}) {
    return Recipe(
      id: id,
      title: title,
      description: description,
      difficulty: difficulty,
      prepTimeMinutes: prepTimeMinutes,
      bakeTimeMinutes: bakeTimeMinutes,
      thumbnailUrl: thumbnailUrl,
      category: category,
      bakerStaffId: bakerStaffId,
      bakerStaffName: bakerStaffName,
      servings: servings,
      tools: tools,
      ingredients: ingredients,
      steps: steps,
      comments: comments,
      rating: rating,
      isBookmarked: isBookmarked ?? this.isBookmarked,
    );
  }
}
