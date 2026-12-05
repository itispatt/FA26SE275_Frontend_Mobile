import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/recipes/data/models/recipe_search_model.dart';
import '../../features/recipes/domain/entities/comment.dart';
import '../../features/recipes/domain/entities/recipe.dart';

/// Headline numbers for the guest landing page. Each one is the BE's own
/// `totalElements` for a list, never counted on the client; null when that
/// call failed, so the page hides the number instead of showing a wrong one.
class LandingStats {
  const LandingStats({this.recipeCount, this.categoryCount, this.ratingCount});

  final int? recipeCount;
  final int? categoryCount;
  final int? ratingCount;
}

/// Read-only data for the guest landing page (`GuestHomeScreen`). Every call
/// here hits an endpoint that `SecurityConfig` serves without a token:
/// `GET /recipes/search` (guests only get PUBLISHED rows), `/recipe-categories`,
/// `/recipe-ratings` and `/recipe-comments`.
///
/// Deliberately separate from [RecipeService]: its `search` first loads the
/// signed-in customer's bookmarks via `/customers/me`, which a guest can't
/// call. Products and vouchers need a token on the BE, so they are not here.
class LandingService {
  factory LandingService() => instance;

  LandingService._internal() : _dio = DioClient.instance.dio;

  static final LandingService instance = LandingService._internal();

  final Dio _dio;

  /// Shortest comment worth showing as community feedback; filters out
  /// test rows like "abc" or "ok".
  static const _minCommentLength = 15;

  /// Comments fetched before filtering; enough to still have a few left
  /// after dropping replies, deleted and too-short ones.
  static const _commentScanSize = 30;

  Map<String, dynamic> _page(Response<Map<String, dynamic>> res) => res.data!['data'] as Map<String, dynamic>;

  int? _total(Response<Map<String, dynamic>> res) => (_page(res)['totalElements'] as num?)?.toInt();

  /// `totalElements` of [path] with `size=1`, or null if the call fails.
  Future<int?> _count(String path, [Map<String, dynamic> query = const {}]) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: {...query, 'page': 0, 'size': 1});
      return _total(res);
    } on DioException {
      return null;
    }
  }

  Future<LandingStats> getStats() async {
    final results = await Future.wait([
      _count(ApiConstants.recipeSearch, {'recipeStatus': 'PUBLISHED'}),
      _count(ApiConstants.recipeCategories),
      _count(ApiConstants.recipeRatings),
    ]);
    return LandingStats(recipeCount: results[0], categoryCount: results[1], ratingCount: results[2]);
  }

  /// Recipe categories, A-Z (the BE default sort).
  Future<List<({String id, String name})>> getCategories({int limit = 12}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      ApiConstants.recipeCategories,
      queryParameters: {'page': 0, 'size': limit},
    );
    final content = _page(res)['content'] as List? ?? const [];
    return [
      for (final e in content.cast<Map<String, dynamic>>())
        if ((e['name'] as String? ?? '').trim().isNotEmpty) (id: e['id'] as String, name: (e['name'] as String).trim()),
    ];
  }

  /// Best-rated published recipes. Kept small: the search endpoint is slow
  /// per row on the BE (see the note in `CustomerHomeScreen._load`).
  Future<List<Recipe>> getFeaturedRecipes({int size = 3}) async {
    final results = await Future.wait([
      _dio.get<Map<String, dynamic>>(
        ApiConstants.recipeSearch,
        queryParameters: {'recipeStatus': 'PUBLISHED', 'page': 0, 'size': size, 'sort': 'averageRating,desc'},
      ),
      // Category names for the card badge; the card just omits it if this fails.
      getCategories(limit: 200).catchError((Object _) => <({String id, String name})>[]),
    ]);
    final res = results[0] as Response<Map<String, dynamic>>;
    final categories = results[1] as List<({String id, String name})>;
    final nameById = {for (final c in categories) c.id: c.name};
    final content = _page(res)['content'] as List? ?? const [];
    return content.map((e) {
      final model = RecipeSearchModel.fromJson(e as Map<String, dynamic>);
      return model.toEntity().copyWith(category: nameById[model.categoryId] ?? '');
    }).toList();
  }

  /// Newest top-level comments with real content, newest first.
  Future<List<Comment>> getRecentComments({int limit = 3}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      ApiConstants.recipeComments,
      queryParameters: {'page': 0, 'size': _commentScanSize, 'sort': 'createdAt,desc'},
    );
    final content = _page(res)['content'] as List? ?? const [];
    return content
        .map((e) => Comment.fromJson(e as Map<String, dynamic>))
        .where((c) => !c.deleted && c.parentId == null && c.content.trim().length >= _minCommentLength)
        .take(limit)
        .toList();
  }
}
