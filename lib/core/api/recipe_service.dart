import 'package:dio/dio.dart';
import '../network/dio_client.dart';
import '../../features/recipes/domain/entities/baker_staff_profile.dart';
import '../../features/recipes/domain/entities/comment.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../features/recipes/data/models/baker_staff_profile_model.dart';
import '../../features/recipes/data/models/recipe_model.dart';
import '../../features/recipes/data/models/recipes_response.dart';

/// Class-based service for the recipes/bakerstaff catalog. No real backend
/// exists yet, so every method is backed by the seed data below instead of
/// `_dio` — each has a `// TODO` marking the real call to make once a
/// backend is wired up. Bookmark state lives here (not on the model) since
/// it's genuinely service-owned, mutable state, not part of the catalog data.
class RecipeService {
  RecipeService() : _dio = DioClient.instance.dio;

  // ignore: unused_field
  final Dio _dio;
  final Set<String> _bookmarkedIds = {};

  final List<BakerStaffProfileModel> _bakerStaff = const [
    BakerStaffProfileModel(
      id: 'bs1',
      name: 'Baker Bao',
      bio: 'Sourdough and viennoiserie specialist.',
      recipeIds: ['r1', 'r3'],
    ),
    BakerStaffProfileModel(id: 'bs2', name: 'Chef Lan', bio: 'Cakes and decorating.', recipeIds: ['r2']),
  ];

  final List<RecipeModel> _recipes = [
    RecipeModel(
      id: 'r1',
      title: 'Classic Sourdough Loaf',
      description: 'A naturally leavened loaf with a crisp crust and open crumb.',
      difficulty: RecipeDifficulty.medium,
      prepTimeMinutes: 40,
      bakeTimeMinutes: 45,
      category: 'Bread',
      bakerStaffId: 'bs1',
      bakerStaffName: 'Baker Bao',
      rating: const Rating(average: 4.6, count: 128),
      servings: 2,
      tools: const ['Dutch oven', 'Bench scraper', 'Proofing basket'],
      ingredients: const [
        RecipeIngredient(id: 'i1', name: 'Bread flour', quantity: '500g', productId: 'p1'),
        RecipeIngredient(id: 'i2', name: 'Water', quantity: '350ml'),
        RecipeIngredient(id: 'i3', name: 'Sourdough starter', quantity: '100g'),
        RecipeIngredient(id: 'i4', name: 'Salt', quantity: '10g'),
      ],
      steps: const [
        RecipeStep(stepNumber: 1, instruction: 'Mix flour and water, rest 30 minutes (autolyse).'),
        RecipeStep(stepNumber: 2, instruction: 'Add starter and salt, mix until combined.'),
        RecipeStep(stepNumber: 3, instruction: 'Bulk ferment 4-5 hours with folds every 30 minutes.'),
        RecipeStep(stepNumber: 4, instruction: 'Shape, proof overnight in the fridge.'),
        RecipeStep(stepNumber: 5, instruction: 'Bake at 230°C in a covered pot for 45 minutes.'),
      ],
      comments: [
        Comment(
          id: 'c1',
          authorName: 'Minh Anh',
          content: 'Great recipe! The crust came out perfectly crisp.',
          stars: 5,
          createdAt: DateTime(2026, 9, 2),
          replies: [
            Comment(
              id: 'c1r1',
              authorName: 'Baker Bao',
              content: 'Thank you! Glad it worked out.',
              stars: 0,
              createdAt: DateTime(2026, 9, 2, 10),
            ),
          ],
        ),
        Comment(
          id: 'c2',
          authorName: 'Thu Hang',
          content: 'Mine did not rise as much, any tips?',
          stars: 3,
          createdAt: DateTime(2026, 9, 4),
        ),
        Comment(id: 'c3', authorName: 'Ngoc Lan', content: 'Solid everyday loaf recipe.', stars: 4, createdAt: DateTime(2026, 9, 6)),
      ],
    ),
    RecipeModel(
      id: 'r2',
      title: 'Vanilla Birthday Cake',
      description: 'A soft vanilla sponge with buttercream frosting.',
      difficulty: RecipeDifficulty.easy,
      prepTimeMinutes: 25,
      bakeTimeMinutes: 30,
      category: 'Cake',
      bakerStaffId: 'bs2',
      bakerStaffName: 'Chef Lan',
      rating: const Rating(average: 4.8, count: 94),
      servings: 8,
      tools: const ['Stand mixer', '8-inch cake pan', 'Offset spatula'],
      ingredients: const [
        RecipeIngredient(id: 'i5', name: 'Cake flour', quantity: '300g', productId: 'p2'),
        RecipeIngredient(id: 'i6', name: 'Sugar', quantity: '250g', productId: 'p3'),
        RecipeIngredient(id: 'i7', name: 'Butter', quantity: '200g', productId: 'p4'),
        RecipeIngredient(id: 'i8', name: 'Eggs', quantity: '4'),
      ],
      steps: const [
        RecipeStep(stepNumber: 1, instruction: 'Cream butter and sugar until pale and fluffy.'),
        RecipeStep(stepNumber: 2, instruction: 'Add eggs one at a time, then sifted flour.'),
        RecipeStep(stepNumber: 3, instruction: 'Bake at 175°C for 30 minutes.'),
        RecipeStep(stepNumber: 4, instruction: 'Cool fully, then frost with buttercream.'),
      ],
    ),
    RecipeModel(
      id: 'r3',
      title: 'Butter Croissants',
      description: 'Flaky, laminated pastry with a buttery crumb.',
      difficulty: RecipeDifficulty.hard,
      prepTimeMinutes: 90,
      bakeTimeMinutes: 20,
      category: 'Pastry',
      bakerStaffId: 'bs1',
      bakerStaffName: 'Baker Bao',
      rating: const Rating(average: 4.4, count: 61),
      servings: 8,
      tools: const ['Rolling pin', 'Dough sheeter', 'Pastry brush'],
      ingredients: const [
        RecipeIngredient(id: 'i9', name: 'Flour', quantity: '500g', productId: 'p1'),
        RecipeIngredient(id: 'i10', name: 'Butter block', quantity: '250g', productId: 'p4'),
        RecipeIngredient(id: 'i11', name: 'Milk', quantity: '150ml'),
        RecipeIngredient(id: 'i12', name: 'Yeast', quantity: '7g'),
      ],
      steps: const [
        RecipeStep(stepNumber: 1, instruction: 'Make the dough and chill overnight.'),
        RecipeStep(stepNumber: 2, instruction: 'Laminate with butter block, three folds.'),
        RecipeStep(stepNumber: 3, instruction: 'Shape into croissants, proof 2 hours.'),
        RecipeStep(stepNumber: 4, instruction: 'Bake at 200°C for 18-20 minutes.'),
      ],
    ),
  ];

  Future<RecipesResponse> getAll({String? search, String? category}) async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.recipes, queryParameters: {'search': search, 'category': category});`
      await Future<void>.delayed(const Duration(milliseconds: 300));
      var results = _recipes.toList();
      if (search != null && search.trim().isNotEmpty) {
        final query = search.trim().toLowerCase();
        results = results
            .where(
              (r) =>
                  r.title.toLowerCase().contains(query) ||
                  r.ingredients.any((i) => i.name.toLowerCase().contains(query)),
            )
            .toList();
      }
      if (category != null) {
        results = results.where((r) => r.category == category).toList();
      }
      final data = results.map((m) => m.toEntity(isBookmarked: _bookmarkedIds.contains(m.id))).toList();
      return RecipesResponse(data: data, hasNextPage: false, totalCount: data.length);
    } catch (e) {
      throw Exception('Failed to load recipes: $e');
    }
  }

  Future<Recipe> getById(String id) async {
    try {
      // TODO: replace with `final res = await _dio.get('${ApiConstants.recipes}/$id');`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final model = _recipes.firstWhere((r) => r.id == id, orElse: () => throw Exception('Recipe $id not found'));
      return model.toEntity(isBookmarked: _bookmarkedIds.contains(id));
    } catch (e) {
      throw Exception('Failed to load recipe: $e');
    }
  }

  Future<BakerStaffProfile> getBakerStaffProfile(String id) async {
    try {
      // TODO: replace with `final res = await _dio.get('${ApiConstants.bakerStaffProfiles}/$id');`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final model = _bakerStaff.firstWhere(
        (b) => b.id == id,
        orElse: () => const BakerStaffProfileModel(id: '', name: 'Unknown', bio: ''),
      );
      return model.toEntity();
    } catch (e) {
      throw Exception('Failed to load baker staff profile: $e');
    }
  }

  Future<bool> toggleBookmark(String recipeId) async {
    try {
      // TODO: replace with `await _dio.post('${ApiConstants.recipeBookmarks}/$recipeId/toggle');`
      if (_bookmarkedIds.contains(recipeId)) {
        _bookmarkedIds.remove(recipeId);
      } else {
        _bookmarkedIds.add(recipeId);
      }
      return _bookmarkedIds.contains(recipeId);
    } catch (e) {
      throw Exception('Failed to toggle bookmark: $e');
    }
  }

  Future<List<Recipe>> getBookmarked() async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.recipeBookmarks);`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      return _recipes.where((r) => _bookmarkedIds.contains(r.id)).map((m) => m.toEntity(isBookmarked: true)).toList();
    } catch (e) {
      throw Exception('Failed to load bookmarked recipes: $e');
    }
  }
}
