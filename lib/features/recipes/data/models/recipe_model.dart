import '../../domain/entities/comment.dart';
import '../../domain/entities/recipe.dart';

RecipeDifficulty _difficultyFromJson(String? value) {
  return RecipeDifficulty.values.firstWhere((d) => d.name == value, orElse: () => RecipeDifficulty.easy);
}

/// Data-layer model: owns `fromJson`/`toJson` and maps to the domain [Recipe]
/// entity via [toEntity]. `isBookmarked` isn't part of the wire format — it's
/// merged in by [RecipeService] from its own bookmark state.
class RecipeModel {
  const RecipeModel({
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

  factory RecipeModel.fromJson(Map<String, dynamic> json) {
    return RecipeModel(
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
      comments: (json['comments'] as List? ?? const [])
          .map((e) => Comment.fromJson(e as Map<String, dynamic>))
          .toList(),
      rating: json['rating'] == null
          ? const Rating(average: 0, count: 0)
          : Rating.fromJson(json['rating'] as Map<String, dynamic>),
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
  };

  Recipe toEntity({bool isBookmarked = false}) {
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
      isBookmarked: isBookmarked,
    );
  }
}
