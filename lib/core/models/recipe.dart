import 'comment.dart';

enum RecipeDifficulty { easy, medium, hard }

RecipeDifficulty _difficultyFromJson(String? value) {
  return RecipeDifficulty.values.firstWhere(
    (d) => d.name == value,
    orElse: () => RecipeDifficulty.easy,
  );
}

class RecipeIngredient {
  const RecipeIngredient({required this.id, required this.name, required this.quantity, this.productId});

  final String id;
  final String name;
  final String quantity;
  /// Links to a [Product] so the UI can offer "Add to Cart" per ingredient.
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

  factory Recipe.fromJson(Map<String, dynamic> json) {
    return Recipe(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      difficulty: _difficultyFromJson(json['difficulty'] as String?),
      prepTimeMinutes: (json['prepTimeMinutes'] as num?)?.toInt() ?? 0,
      bakeTimeMinutes: (json['bakeTimeMinutes'] as num?)?.toInt() ?? 0,
      thumbnailUrl: json['thumbnailUrl'] as String?,
      category: json['category'] as String? ?? '',
      bakerStaffId: json['bakerStaffId'] as String? ?? '',
      bakerStaffName: json['bakerStaffName'] as String? ?? '',
      servings: (json['servings'] as num?)?.toInt() ?? 1,
      tools: (json['tools'] as List? ?? const []).map((e) => e as String).toList(),
      ingredients: (json['ingredients'] as List? ?? const [])
          .map((e) => RecipeIngredient.fromJson(e as Map<String, dynamic>))
          .toList(),
      steps: (json['steps'] as List? ?? const []).map((e) => RecipeStep.fromJson(e as Map<String, dynamic>)).toList(),
      comments:
          (json['comments'] as List? ?? const []).map((e) => Comment.fromJson(e as Map<String, dynamic>)).toList(),
      rating: json['rating'] == null ? const Rating(average: 0, count: 0) : Rating.fromJson(json['rating'] as Map<String, dynamic>),
      isBookmarked: json['isBookmarked'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'difficulty': difficulty.name,
        'prepTimeMinutes': prepTimeMinutes,
        'bakeTimeMinutes': bakeTimeMinutes,
        'thumbnailUrl': thumbnailUrl,
        'category': category,
        'bakerStaffId': bakerStaffId,
        'bakerStaffName': bakerStaffName,
        'servings': servings,
        'tools': tools,
        'ingredients': ingredients.map((e) => e.toJson()).toList(),
        'steps': steps.map((e) => e.toJson()).toList(),
        'comments': comments.map((e) => e.toJson()).toList(),
        'rating': rating.toJson(),
        'isBookmarked': isBookmarked,
      };
}
