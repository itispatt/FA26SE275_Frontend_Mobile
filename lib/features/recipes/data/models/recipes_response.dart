import '../../domain/entities/recipe.dart';

class RecipesResponse {
  const RecipesResponse({required this.data, required this.hasNextPage, required this.totalCount});

  final List<Recipe> data;
  final bool hasNextPage;
  final int totalCount;
}
