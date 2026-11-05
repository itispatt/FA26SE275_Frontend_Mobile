import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/recipes/domain/entities/baker_staff_profile.dart';
import '../../features/recipes/domain/entities/comment.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../features/recipes/data/models/baker_staff_profile_model.dart';
import '../../features/recipes/data/models/recipe_model.dart';
import '../../features/recipes/data/models/recipe_search_model.dart';
import '../../features/recipes/data/models/recipes_response.dart';

/// Class-based service for the recipes/bakerstaff catalog. [search] hits the
/// real `/api/v1/recipes/search` backend, and bookmarks/ratings hit
/// `/api/v1/recipe-bookmarks` and `/api/v1/recipe-ratings` (see BE's
/// `RecipeBookmarkController` / `RecipeRatingController`); the rest still
/// read the seed data below, each with a `// TODO` marking the real call to
/// make once wired up. Bookmark state lives here (not on the model) since
/// it's genuinely service-owned, mutable state, not part of the catalog data.
///
/// Singleton (mirrors [DioClient]) — every screen does `RecipeService()`
/// expecting one shared instance; before this was a plain constructor, each
/// screen got its own `_bookmarkIdByRecipe` cache, so a bookmark toggled on
/// one screen wouldn't show as bookmarked on another until that other
/// screen's cache happened to be reloaded from scratch.
class RecipeService {
  factory RecipeService() => instance;

  RecipeService._internal() : _dio = DioClient.instance.dio;

  static final RecipeService instance = RecipeService._internal();

  final Dio _dio;

  /// recipeId -> that bookmark row's id, for the signed-in customer. Lazily
  /// filled by [_ensureBookmarksLoaded] from `GET .../user/{customerId}`
  /// (there's no "is this recipe bookmarked by me" endpoint), then kept in
  /// sync by [toggleBookmark] so repeat lookups don't re-hit the network.
  final Map<String, String> _bookmarkIdByRecipe = {};
  bool _bookmarksLoaded = false;
  String? _customerId;
  String? _myUserId;

  /// Clears every per-account cache (bookmark ids, customer/user id). This
  /// is a singleton reused across the app's lifetime, so without this, a
  /// sign-out followed by signing into a *different* account would keep
  /// serving the previous account's cached ids — e.g. bookmark state could
  /// be checked against the wrong customer. Call on every sign-out (see
  /// `AuthSession.signOut`).
  void resetSession() {
    _bookmarkIdByRecipe.clear();
    _bookmarksLoaded = false;
    _customerId = null;
    _myUserId = null;
  }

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

  /// Real backend call to `GET /api/v1/recipes/search`. `recipeStatus` fixed
  /// to `PUBLISHED` since this is the customer-facing browse/search screen —
  /// drafts belong to the baker-staff authoring flow, not here.
  Future<RecipesResponse> search({String? query, RecipeDifficulty? difficulty, int page = 0, int size = 30}) async {
    try {
      await _ensureBookmarksLoaded();
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.recipeSearch,
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'search': query.trim(),
          if (difficulty != null) 'difficulty': difficulty.name.toUpperCase(),
          'recipeStatus': 'PUBLISHED',
          'page': page,
          'size': size,
          'sort': 'createdAt,desc',
        },
      );
      final page0 = res.data!['data'] as Map<String, dynamic>;
      final content = (page0['content'] as List? ?? const [])
          .map((e) => RecipeSearchModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final data = content.map((m) => m.toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(m.id))).toList();
      final totalPages = (page0['totalPages'] as num?)?.toInt() ?? 1;
      final currentPage = (page0['currentPage'] as num?)?.toInt() ?? 0;
      final totalElements = (page0['totalElements'] as num?)?.toInt() ?? data.length;
      return RecipesResponse(data: data, hasNextPage: currentPage + 1 < totalPages, totalCount: totalElements);
    } on DioException catch (e) {
      throw Exception('Không thể tìm kiếm công thức: ${e.message}');
    }
  }

  /// Mock catalog browse — superseded by [search] for the customer-facing
  /// screen; kept for the few call sites (e.g. baker-staff profile recipe
  /// list) not yet wired to the real backend.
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
      await _ensureBookmarksLoaded();
      final data = results.map((m) => m.toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(m.id))).toList();
      return RecipesResponse(data: data, hasNextPage: false, totalCount: data.length);
    } catch (e) {
      throw Exception('Không thể tải công thức: $e');
    }
  }

  /// Real backend call to `GET /api/v1/recipes/{id}` — same `RecipeResponse`
  /// shape as a `search` result row, so it shares [RecipeSearchModel].
  Future<Recipe> getById(String id) async {
    try {
      await _ensureBookmarksLoaded();
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.recipes}/$id');
      final model = RecipeSearchModel.fromJson(res.data!['data'] as Map<String, dynamic>);
      final stats = await getRatingStats(id);
      return model.toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(id)).copyWith(rating: stats.rating);
    } on DioException catch (e) {
      throw Exception('Không thể tải công thức: ${e.message}');
    }
  }

  Future<BakerStaffProfile> getBakerStaffProfile(String id) async {
    try {
      // TODO: replace with `final res = await _dio.get('${ApiConstants.bakerStaffProfiles}/$id');`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final model = _bakerStaff.firstWhere(
        (b) => b.id == id,
        orElse: () => const BakerStaffProfileModel(id: '', name: 'Không xác định', bio: ''),
      );
      return model.toEntity();
    } catch (e) {
      throw Exception('Không thể tải hồ sơ nhân viên làm bánh: $e');
    }
  }

  /// Real backend call to `GET /api/v1/customers/me` — only [UUID]
  /// `customerId` is used here, cached for the session since it never
  /// changes for a signed-in user.
  Future<String> _getCustomerId() async {
    final cached = _customerId;
    if (cached != null) return cached;
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.customersMe);
    final id = (res.data!['data'] as Map<String, dynamic>)['customerId'] as String;
    _customerId = id;
    return id;
  }

  /// Fills [_bookmarkIdByRecipe] from `GET .../user/{customerId}`. Cached
  /// after the first successful call — there is no "is this recipe
  /// bookmarked by me" endpoint, so this is the only way to know bookmark
  /// state for a list of recipes.
  ///
  /// [force] re-fetches even if already loaded and *rethrows* on failure,
  /// for [toggleBookmark]/[getBookmarked] where acting on stale/empty state
  /// is the actual bug being guarded against (and the caller should see why
  /// it failed). The non-forced, swallow-errors path is for [search]/
  /// [getById], where a bookmark-list hiccup shouldn't break recipe
  /// browsing — they just show bookmark state as unknown instead.
  Future<void> _ensureBookmarksLoaded({bool force = false}) async {
    if (_bookmarksLoaded && !force) return;
    try {
      final customerId = await _getCustomerId();
      final res = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeBookmarks}/user/$customerId',
        queryParameters: {'size': 500},
      );
      final page = res.data!['data'] as Map<String, dynamic>;
      final content = page['content'] as List? ?? const [];
      _bookmarkIdByRecipe.clear();
      for (final e in content) {
        final m = e as Map<String, dynamic>;
        _bookmarkIdByRecipe[m['recipeId'] as String] = m['id'] as String;
      }
      _bookmarksLoaded = true;
    } on DioException catch (e) {
      if (force) throw Exception(_backendMessage(e));
      // Not signed in yet, or a transient failure — leave bookmarks unknown
      // rather than failing the recipe list/detail call that triggered this.
    }
  }

  /// The backend's `ApiResponse.message` when present (e.g. "Bookmark
  /// already exists"), falling back to Dio's own message — far more useful
  /// in a SnackBar than a generic "Http status error [400]".
  String _backendMessage(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    return e.message ?? e.toString();
  }

  /// Real backend call: creates via `POST /api/v1/recipe-bookmarks` or
  /// removes via `DELETE /api/v1/recipe-bookmarks/{id}`. Always force-syncs
  /// with the server first, rather than trusting the cache, so this can
  /// never act on stale bookmark state.
  Future<bool> toggleBookmark(String recipeId) async {
    try {
      await _ensureBookmarksLoaded(force: true);
      final existingId = _bookmarkIdByRecipe[recipeId];
      if (existingId != null) {
        await _dio.delete<void>('${ApiConstants.recipeBookmarks}/$existingId');
        _bookmarkIdByRecipe.remove(recipeId);
        return false;
      }
      try {
        final res = await _dio.post<Map<String, dynamic>>(ApiConstants.recipeBookmarks, data: {'recipeId': recipeId});
        final created = res.data!['data'] as Map<String, dynamic>;
        _bookmarkIdByRecipe[recipeId] = created['id'] as String;
        return true;
      } on DioException {
        // The backend can hold a bookmark row our cache missed (e.g. a
        // leftover from an earlier race) and rejects the duplicate create
        // with a generic 500 that hides the real "already exists" reason.
        // Re-sync once more and treat a now-visible row as success rather
        // than surfacing that opaque error — the end state (bookmarked) is
        // what the user asked for either way.
        await _ensureBookmarksLoaded(force: true);
        if (_bookmarkIdByRecipe.containsKey(recipeId)) return true;
        rethrow;
      }
    } on DioException catch (e) {
      throw Exception('Không thể cập nhật trạng thái lưu: ${_backendMessage(e)}');
    }
  }

  /// Real backend call: lists the signed-in customer's bookmarks, then
  /// fetches each bookmarked recipe's full detail (the bookmark row itself
  /// only carries `recipeId`, not the recipe's data). Force-syncs first so
  /// this screen always reflects the server, not whatever the cache held
  /// from earlier in the session.
  Future<List<Recipe>> getBookmarked() async {
    try {
      await _ensureBookmarksLoaded(force: true);
      final recipeIds = _bookmarkIdByRecipe.keys.toList();
      final recipes = await Future.wait(recipeIds.map(getById));
      return recipes;
    } on DioException catch (e) {
      throw Exception('Không thể tải công thức đã lưu: ${e.message}');
    }
  }

  /// Force-resyncs bookmark state from the server and returns the current
  /// set of bookmarked recipe ids. For a screen that already has its own
  /// `Recipe` list loaded (with `isBookmarked` baked in at fetch time) to
  /// re-check those flags after returning from somewhere else that could
  /// have changed them (e.g. the saved-recipes screen) — without
  /// re-fetching the whole recipe list. Without this, a card's bookmark
  /// icon can show stale state, and tapping it then "fixes" the mismatch
  /// server-side on the first tap without changing what's on screen,
  /// making it look like the tap did nothing.
  Future<Set<String>> refreshBookmarkedIds() async {
    await _ensureBookmarksLoaded(force: true);
    return _bookmarkIdByRecipe.keys.toSet();
  }

  /// Real backend call to `GET /api/v1/recipe-ratings/recipe/{recipeId}`.
  /// There's no server-side aggregate, so this fetches the total count first
  /// and then the full page to average + bucket client-side — two calls, but
  /// exact rather than approximated from a capped page size.
  Future<RecipeRatingStats> getRatingStats(String recipeId) async {
    try {
      final countRes = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeRatings}/recipe/$recipeId',
        queryParameters: {'size': 1},
      );
      final total = ((countRes.data!['data'] as Map<String, dynamic>)['totalElements'] as num?)?.toInt() ?? 0;
      if (total == 0) return RecipeRatingStats.empty;

      final fullRes = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeRatings}/recipe/$recipeId',
        queryParameters: {'size': total},
      );
      final content = (fullRes.data!['data'] as Map<String, dynamic>)['content'] as List? ?? const [];
      final scores = content.map((e) => ((e as Map<String, dynamic>)['score'] as num).toInt()).toList();
      final average = scores.isEmpty ? 0.0 : scores.reduce((a, b) => a + b) / scores.length;
      final breakdown = <int, int>{for (var s = 1; s <= 5; s++) s: scores.where((score) => score == s).length};
      return RecipeRatingStats(rating: Rating(average: average, count: total), breakdown: breakdown);
    } on DioException {
      return RecipeRatingStats.empty;
    }
  }

  /// Real backend call to `GET /api/v1/recipe-ratings/user/{customerId}`,
  /// filtered client-side to this recipe — there's no "my rating for this
  /// recipe" endpoint either.
  Future<MyRecipeRating?> getMyRating(String recipeId) async {
    final customerId = await _getCustomerId();
    final res = await _dio.get<Map<String, dynamic>>(
      '${ApiConstants.recipeRatings}/user/$customerId',
      queryParameters: {'size': 500},
    );
    final content = (res.data!['data'] as Map<String, dynamic>)['content'] as List? ?? const [];
    for (final e in content) {
      final m = e as Map<String, dynamic>;
      if (m['recipeId'] == recipeId) {
        return MyRecipeRating(id: m['id'] as String, score: (m['score'] as num).toInt());
      }
    }
    return null;
  }

  /// Real backend call: `POST /api/v1/recipe-ratings` the first time the
  /// customer rates this recipe, `PUT .../{id}` to change it afterwards (the
  /// backend rejects a second rating for the same recipe/customer pair).
  Future<void> submitRating(String recipeId, int score) async {
    try {
      final existing = await getMyRating(recipeId);
      if (existing != null) {
        await _dio.put<void>('${ApiConstants.recipeRatings}/${existing.id}', data: {'recipeId': recipeId, 'score': score});
      } else {
        await _dio.post<void>(ApiConstants.recipeRatings, data: {'recipeId': recipeId, 'score': score});
      }
    } on DioException catch (e) {
      throw Exception('Không thể gửi đánh giá: ${e.message}');
    }
  }

  /// Real backend call to `GET /api/v1/users/me` — only the account's own
  /// `id` is needed here, to know which `RecipeComment.userId` rows are the
  /// signed-in user's own (there's no "is this comment mine" flag from the
  /// backend). Cached for the session like [_getCustomerId].
  Future<String> _getMyUserId() async {
    final cached = _myUserId;
    if (cached != null) return cached;
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
    final data = res.data?['data'] as Map<String, dynamic>?;
    final id = data?['id'] as String?;
    if (id == null) return '';
    _myUserId = id;
    return id;
  }

  /// Real backend call to `GET /api/v1/recipe-comments/recipe/{recipeId}`.
  /// The backend returns a flat page mixing top-level comments and replies
  /// (linked by `parentId`), so — same two-call pattern as [getRatingStats],
  /// since there's no way to request "just the top-level ones plus their
  /// replies" — this fetches the total count, then the full set, and builds
  /// the reply tree client-side. Top-level comments are newest-first;
  /// replies within a comment are oldest-first (natural reading order).
  Future<List<Comment>> getComments(String recipeId) async {
    try {
      final myUserId = await _getMyUserId();
      final countRes = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeComments}/recipe/$recipeId',
        queryParameters: {'size': 1},
      );
      final total = ((countRes.data!['data'] as Map<String, dynamic>)['totalElements'] as num?)?.toInt() ?? 0;
      if (total == 0) return const [];

      final fullRes = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeComments}/recipe/$recipeId',
        queryParameters: {'size': total, 'sort': 'createdAt,asc'},
      );
      final content = (fullRes.data!['data'] as Map<String, dynamic>)['content'] as List? ?? const [];
      final all = content
          .map((e) => Comment.fromJson(e as Map<String, dynamic>, myUserId: myUserId))
          .toList();

      final byParent = <String?, List<Comment>>{};
      for (final comment in all) {
        byParent.putIfAbsent(comment.parentId, () => []).add(comment);
      }
      Comment attachReplies(Comment comment) {
        final children = byParent[comment.id] ?? const [];
        return comment.copyWith(replies: children.map(attachReplies).toList());
      }

      final topLevel = (byParent[null] ?? const []).map(attachReplies).toList();
      topLevel.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return topLevel;
    } on DioException catch (e) {
      throw Exception('Không thể tải bình luận: ${_backendMessage(e)}');
    } catch (e) {
      throw Exception('Không thể tải bình luận: $e');
    }
  }

  /// Real backend call: `POST /api/v1/recipe-comments`. [parentId] creates a
  /// reply to an existing comment; omitted, it creates a top-level comment.
  Future<void> createComment(String recipeId, String content, {String? parentId}) async {
    try {
      await _dio.post<void>(
        ApiConstants.recipeComments,
        data: {'recipeId': recipeId, 'content': content, if (parentId != null) 'parentId': parentId},
      );
    } on DioException catch (e) {
      throw Exception('Không thể đăng bình luận: ${_backendMessage(e)}');
    }
  }

  /// Real backend call: `PUT /api/v1/recipe-comments/{id}`. The backend
  /// requires `recipeId` and `content` on every update, and treats a missing
  /// `parentId` as "detach from parent" — so [parentId] must be re-sent to
  /// keep an edited reply nested under the same comment.
  Future<void> updateComment(String commentId, String recipeId, String content, {String? parentId}) async {
    try {
      await _dio.put<void>(
        '${ApiConstants.recipeComments}/$commentId',
        data: {'recipeId': recipeId, 'content': content, if (parentId != null) 'parentId': parentId},
      );
    } on DioException catch (e) {
      throw Exception('Không thể cập nhật bình luận: ${_backendMessage(e)}');
    }
  }

  /// Real backend call: `DELETE /api/v1/recipe-comments/{id}`.
  Future<void> deleteComment(String commentId) async {
    try {
      await _dio.delete<void>('${ApiConstants.recipeComments}/$commentId');
    } on DioException catch (e) {
      throw Exception('Không thể xóa bình luận: ${_backendMessage(e)}');
    }
  }
}
