import 'dart:io';

import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/recipes/domain/entities/comment.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../features/recipes/data/models/recipe_search_model.dart';
import '../../features/recipes/data/models/recipes_response.dart';
import '../../features/recipes/data/models/recipe_recommendation_response.dart';
import '../../features/recipes/data/models/recipe_suggestion_models.dart';
import '../../features/recipes/data/models/recipe_video_extraction_models.dart';
import '../../features/recipes/data/models/recipe_draft.dart';

/// Class-based service for the recipes/bakerstaff catalog — every method
/// here hits the real backend (`RecipeController`, `RecipeBookmarkController`,
/// `RecipeRatingController`, `RecipeCommentController`,
/// `RecipeSuggestionController`, `CustomerPublicProfileController`). Bookmark
/// state lives here (not on the model) since it's genuinely service-owned,
/// mutable state, not part of the catalog data.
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

  /// Page size used to fetch a recipe's full ratings/comments in one call
  /// (see [getRatingStats]/[getComments]) instead of a count-then-refetch
  /// round trip. Large enough that a real recipe is unlikely to exceed it.
  static const _ratingsPageSize = 1000;

  /// recipeId -> that bookmark row's id, for the signed-in customer. Lazily
  /// filled by [_ensureBookmarksLoaded] from `GET .../user/{customerId}`
  /// (there's no "is this recipe bookmarked by me" endpoint), then kept in
  /// sync by [toggleBookmark] so repeat lookups don't re-hit the network.
  final Map<String, String> _bookmarkIdByRecipe = {};
  bool _bookmarksLoaded = false;
  String? _customerId;
  String? _myUserId;

  /// categoryId -> display name, lazily filled from `GET /recipe-categories`
  /// (`RecipeCategoryController`) — a recipe only carries `categoryId` on
  /// the wire, never a name, so every screen showing a recipe's category
  /// needs this resolved first.
  final Map<String, String> _categoryNameById = {};
  bool _categoriesLoaded = false;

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

  /// Fills [_categoryNameById] from `GET /recipe-categories` (`size: 200` —
  /// there's no reason to expect more categories than that, and the
  /// endpoint has no "fetch all" option). Cached for the app's lifetime:
  /// categories are global reference data, not per-account, so unlike the
  /// bookmark cache this never needs to be cleared on sign-out.
  Future<void> _ensureCategoriesLoaded() async {
    if (_categoriesLoaded) return;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.recipeCategories,
        queryParameters: {'size': 200},
      );
      final page = res.data!['data'] as Map<String, dynamic>;
      final content = page['content'] as List? ?? const [];
      for (final e in content) {
        final m = e as Map<String, dynamic>;
        _categoryNameById[m['id'] as String] = m['name'] as String? ?? '';
      }
      _categoriesLoaded = true;
    } on DioException {
      // Leave categories unresolved rather than failing recipe loading.
    }
  }

  /// Real backend call to `GET /api/v1/recipes/search`. `recipeStatus` is
  /// `PUBLISHED` for the customer-facing browse/search screen — drafts belong
  /// to the baker-staff authoring flow, not here. With [personalOnly] it is
  /// `PERSONAL` scoped to the signed-in user (recipes saved from AI video
  /// extraction).
  Future<RecipesResponse> search({
    String? query,
    RecipeDifficulty? difficulty,
    String? userId,
    bool personalOnly = false,
    int page = 0,
    int size = 30,
  }) async {
    try {
      await Future.wait([_ensureBookmarksLoaded(), _ensureCategoriesLoaded()]);
      if (personalOnly) {
        // BE does not filter by owner on its own — never send PERSONAL without
        // a userId, or other users' personal recipes would leak into the list.
        userId = await _getMyUserId();
        if (userId.isEmpty) throw Exception('Không xác định được tài khoản hiện tại');
      }
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.recipeSearch,
        queryParameters: {
          if (query != null && query.trim().isNotEmpty) 'search': query.trim(),
          if (difficulty != null) 'difficulty': difficulty.name.toUpperCase(),
          if (userId != null && userId.isNotEmpty) 'userId': userId,
          'recipeStatus': personalOnly ? 'PERSONAL' : 'PUBLISHED',
          'page': page,
          'size': size,
          'sort': 'createdAt,desc',
        },
      );
      final page0 = res.data!['data'] as Map<String, dynamic>;
      final content = (page0['content'] as List? ?? const [])
          .map((e) => RecipeSearchModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final data = content
          .map((m) => m
              .toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(m.id))
              .copyWith(category: _categoryNameById[m.categoryId] ?? ''))
          .toList();
      final totalPages = (page0['totalPages'] as num?)?.toInt() ?? 1;
      final currentPage = (page0['currentPage'] as num?)?.toInt() ?? 0;
      final totalElements = (page0['totalElements'] as num?)?.toInt() ?? data.length;
      return RecipesResponse(data: data, hasNextPage: currentPage + 1 < totalPages, totalCount: totalElements);
    } on DioException catch (e) {
      throw Exception('Không thể tìm kiếm công thức: ${e.message}');
    }
  }

  /// Real backend call to `GET /api/v1/recipes/{id}` — same `RecipeResponse`
  /// shape as a `search` result row, so it shares [RecipeSearchModel].
  Future<Recipe> getById(String id) async {
    try {
      await Future.wait([_ensureBookmarksLoaded(), _ensureCategoriesLoaded()]);
      // Detail and rating stats are independent requests — fire both before
      // awaiting either, instead of paying for them back-to-back.
      final detailFuture = _dio.get<Map<String, dynamic>>('${ApiConstants.recipes}/$id');
      final statsFuture = getRatingStats(id);
      final res = await detailFuture;
      final model = RecipeSearchModel.fromJson(res.data!['data'] as Map<String, dynamic>);
      final stats = await statsFuture;
      return model
          .toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(id))
          .copyWith(rating: stats.rating, category: _categoryNameById[model.categoryId] ?? '');
    } on DioException catch (e) {
      throw Exception('Không thể tải công thức: ${e.message}');
    }
  }

  /// Real backend call to `GET /recipe-suggestions/ingredients` — the
  /// autocomplete lookup backing the manual ingredient picker (and the
  /// "pick which one you meant" list for an unmatched photo result).
  /// `keyword` left blank returns an unranked name list, not a search.
  Future<List<IngredientCandidate>> searchIngredients({String? keyword, int limit = 10}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.recipeSuggestionIngredients,
        queryParameters: {
          if (keyword != null && keyword.trim().isNotEmpty) 'keyword': keyword.trim(),
          'limit': limit,
        },
      );
      final content = res.data!['data'] as List? ?? const [];
      return content.map((e) => IngredientCandidate.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw Exception('Không thể tìm nguyên liệu: ${_backendMessage(e)}');
    }
  }

  /// Real backend call to `POST /recipe-suggestions/images/recognize`
  /// (multipart, field `file`). Costs loyalty points and one of 5
  /// daily-quota slots — see [_backendMessage] callers for how 402/429 etc.
  /// surface to the user.
  Future<IngredientImageRecognitionResult> recognizeIngredientImage(File image) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.recipeSuggestionImageRecognize,
        data: FormData.fromMap({'file': await MultipartFile.fromFile(image.path)}),
      );
      return IngredientImageRecognitionResult.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw RecipeSuggestionApiException(e.response?.statusCode, _recognitionErrorMessage(e));
    }
  }

  /// Raw `GET /api/v1/recipes/{id}` as an editable [RecipeDraft] — the
  /// [Recipe] entity drops the row ids, step types and media ids a full
  /// `PUT` needs to round-trip.
  Future<RecipeDraft> getRecipeDraft(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.recipes}/$id');
      return RecipeDraft.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw Exception('Không thể tải công thức để chỉnh sửa: ${_backendMessage(e)}');
    }
  }

  /// Real backend call to `PUT /api/v1/recipes/{id}` (full replace — see
  /// [RecipeDraft] for the rules it enforces). Returns the saved recipe.
  Future<Recipe> updateRecipe(RecipeDraft draft) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '${ApiConstants.recipes}/${draft.id}',
        data: draft.toRequestJson(),
      );
      await Future.wait([_ensureBookmarksLoaded(), _ensureCategoriesLoaded()]);
      final model = RecipeSearchModel.fromJson(res.data!['data'] as Map<String, dynamic>);
      return model
          .toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(model.id))
          .copyWith(category: _categoryNameById[model.categoryId] ?? '');
    } on DioException catch (e) {
      // Mirrors client-side [RecipeDraft.validate]; reaching these means the
      // two drifted, so say which rule failed rather than a raw message.
      final byCode = switch (_backendCode(e)) {
        'UNMATCHED_ITEM_NOT_ALLOWED' => 'Chỉ công thức cá nhân mới được giữ nguyên liệu/dụng cụ chưa có trong danh mục.',
        'RAW_NAME_REQUIRED' => 'Có nguyên liệu/dụng cụ chưa có tên.',
        'REF_REQUIRED' || 'STEP_ITEM_NOT_IN_RECIPE' => 'Có bước đang dùng nguyên liệu/dụng cụ không còn trong công thức.',
        'STEP_DURATION_MISMATCH' => 'Thời gian chuẩn bị/nấu phải bằng tổng thời lượng các bước.',
        'STEP_QUANTITY_MISMATCH' => 'Tổng lượng nguyên liệu ở các bước phải bằng lượng trong công thức.',
        'STEP_QUANTITY_EXCEEDS_RECIPE' => 'Lượng dùng ở một bước vượt quá lượng trong công thức.',
        'DUPLICATE_ITEM_IDS' => 'Có nguyên liệu/dụng cụ bị trùng.',
        _ => null,
      };
      if (byCode != null) throw Exception(byCode);
      final message = switch (e.response?.statusCode) {
        403 => 'Bạn không có quyền sửa công thức này.',
        404 => 'Công thức không còn tồn tại.',
        null => 'Không thể lưu, hãy kiểm tra kết nối mạng.',
        _ => 'Không thể lưu công thức: ${_backendMessage(e)}',
      };
      throw Exception(message);
    }
  }

  /// Real backend call to `DELETE /api/v1/recipes/{id}`.
  Future<void> deleteRecipe(String id) async {
    try {
      await _dio.delete<void>('${ApiConstants.recipes}/$id');
      _bookmarkIdByRecipe.remove(id);
    } on DioException catch (e) {
      throw Exception('Không thể xoá công thức: ${_backendMessage(e)}');
    }
  }

  /// All recipe categories, from the same cache [search] resolves names with.
  Future<List<RecipeCategoryOption>> getCategories() async {
    await _ensureCategoriesLoaded();
    return [for (final e in _categoryNameById.entries) RecipeCategoryOption(id: e.key, name: e.value)]
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Real backend call to `GET /api/v1/tools?search=` (tool catalog).
  Future<List<ToolCandidate>> searchTools({String? keyword, int size = 20}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.tools,
        queryParameters: {
          if (keyword != null && keyword.trim().isNotEmpty) 'search': keyword.trim(),
          'size': size,
        },
      );
      final content = (res.data!['data'] as Map<String, dynamic>)['content'] as List? ?? const [];
      return content.map((e) => ToolCandidate.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (e) {
      throw Exception('Không thể tìm dụng cụ: ${_backendMessage(e)}');
    }
  }

  /// Set once the BE answers `EXTRACTION_NOT_CONFIGURED` (feature off / no
  /// API key), so the "Tạo từ video" entry point can be disabled for the rest
  /// of the session instead of letting the customer hit the same wall again.
  bool videoExtractionUnavailable = false;

  /// Real backend call to `POST /api/v1/media/videos` (multipart, field
  /// `file`). Returns the media id to pass to [extractRecipeFromVideo]. No
  /// points are involved yet, so [cancelToken] can safely abort it.
  Future<String> uploadVideo(
    String path, {
    required String fileName,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.mediaVideos,
        data: FormData.fromMap({'file': await MultipartFile.fromFile(path, filename: fileName)}),
        cancelToken: cancelToken,
        onSendProgress: onProgress == null
            ? null
            : (sent, total) {
                if (total > 0) onProgress(sent / total);
              },
        // Up to 50MB over mobile data — the 15s client default is far too short.
        options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 2)),
      );
      return (res.data!['data'] as Map<String, dynamic>)['id'] as String;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      final status = e.response?.statusCode;
      final message = switch (status) {
        413 => 'Video quá lớn (tối đa 50MB).',
        415 => 'Chỉ hỗ trợ video MP4, MOV, WebM.',
        null => 'Không thể tải video lên, hãy kiểm tra kết nối mạng.',
        _ => 'Không thể tải video lên: ${_backendMessage(e)}',
      };
      throw VideoExtractionException(statusCode: status, code: _backendCode(e), message: message, needsReupload: true);
    }
  }

  /// Real backend call to `POST /api/v1/recipes/video-extractions`. Synchronous
  /// and slow (30s to a few minutes; the BE's own AI timeout is ~4 minutes),
  /// so this overrides the client's 15s receive timeout with 5 minutes.
  /// Each call costs points and creates a new PERSONAL recipe — there is no
  /// idempotency key, so callers must never fire it twice for one tap.
  Future<Recipe> extractRecipeFromVideo(String mediaId) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.recipeVideoExtractions,
        data: {'mediaId': mediaId},
        options: Options(receiveTimeout: const Duration(minutes: 5)),
      );
      await _ensureCategoriesLoaded();
      final model = RecipeSearchModel.fromJson(res.data!['data'] as Map<String, dynamic>);
      return model.toEntity().copyWith(category: _categoryNameById[model.categoryId] ?? '');
    } on DioException catch (e) {
      final response = e.response;
      if (response == null) {
        // Client timeout or dropped connection: the BE may well have finished
        // and charged anyway.
        throw const VideoExtractionException(
          message: 'Mất kết nối trong lúc AI đang xử lý.',
          points: PointsOutcome.unknown,
          isConnectionLost: true,
        );
      }
      final error = VideoExtractionException.fromExtraction(
        statusCode: response.statusCode,
        code: _backendCode(e),
        backendMessage: _backendMessageOrNull(e),
      );
      if (error.isFeatureDisabled) videoExtractionUnavailable = true;
      throw error;
    }
  }

  String? _backendCode(DioException e) {
    final data = e.response?.data;
    return data is Map && data['code'] is String ? data['code'] as String : null;
  }

  String? _backendMessageOrNull(DioException e) {
    final data = e.response?.data;
    return data is Map && data['message'] is String ? data['message'] as String : null;
  }

  /// Vietnamese message per the status codes `RecipeSuggestionController`'s
  /// image-recognize endpoint actually returns, since a generic Dio message
  /// ("Http status error [429]") isn't something a customer can act on.
  String _recognitionErrorMessage(DioException e) {
    switch (e.response?.statusCode) {
      case 402:
        return 'Không đủ điểm thưởng để nhận diện ảnh.';
      case 429:
        return 'Bạn đã dùng hết 5 lượt chụp ảnh hôm nay, hãy nhập tay hoặc thử lại vào ngày mai.';
      case 413:
        return 'Ảnh quá lớn (tối đa 5MB).';
      case 415:
        return 'Ảnh phải là JPEG hoặc PNG.';
      case 422:
        return 'AI không thể xử lý ảnh này, hãy thử ảnh khác.';
      case 502:
      case 503:
      case 504:
        return 'Dịch vụ nhận diện ảnh đang quá tải, vui lòng thử lại sau.';
      default:
        return 'Không thể nhận diện ảnh: ${_backendMessage(e)}';
    }
  }

  /// Real backend call to `POST /recipe-suggestions` — pure coverage math
  /// from the chosen `ingredientIds`, no AI involved.
  Future<RecipeSuggestionResult> suggestRecipes(List<String> ingredientIds, {int limit = 3}) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.recipeSuggestions,
        data: {'ingredientIds': ingredientIds, 'limit': limit},
      );
      return RecipeSuggestionResult.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      final message = e.response?.statusCode == 400
          ? 'Nguyên liệu đã chọn không hợp lệ, hãy bỏ bớt hoặc chọn lại.'
          : 'Không thể gợi ý công thức: ${_backendMessage(e)}';
      throw RecipeSuggestionApiException(e.response?.statusCode, message);
    }
  }

  /// Real backend call to `GET /api/v1/recommendations/recipes`
  /// (CUSTOMER only). `count` is 1-20, default 10.
  Future<RecipeRecommendationResponse> getRecommendations({int count = 10}) async {
    try {
      await Future.wait([_ensureBookmarksLoaded(), _ensureCategoriesLoaded()]);
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.recipeRecommendations,
        queryParameters: {'count': count},
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      final recommId = data['recommId'] as String;
      final items = (data['recipes'] as List? ?? const []).map((e) {
        final item = e as Map<String, dynamic>;
        final model = RecipeSearchModel.fromJson(item['recipe'] as Map<String, dynamic>);
        final recipe = model
            .toEntity(isBookmarked: _bookmarkIdByRecipe.containsKey(model.id))
            .copyWith(recommId: recommId, category: _categoryNameById[model.categoryId] ?? '');
        return RecipeRecommendationItem(
          recipe: recipe,
          score: (item['score'] as num?)?.toDouble() ?? 0,
          reasons: (item['reasons'] as List? ?? const []).map((r) => r as String).toList(),
        );
      }).toList();
      return RecipeRecommendationResponse(
        modelVersion: (data['modelVersion'] as num?)?.toInt(),
        recommId: recommId,
        recipes: items,
      );
    } on DioException catch (e) {
      throw Exception('Không thể tải gợi ý công thức: ${_backendMessage(e)}');
    }
  }

  /// Resolves a `COMMENT`-type notification's `refId` (a comment id, not a
  /// recipe id) to the recipe it's on, via `GET /api/v1/recipe-comments/{id}`.
  Future<String> getCommentRecipeId(String commentId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.recipeComments}/$commentId');
      return (res.data!['data'] as Map<String, dynamic>)['recipeId'] as String? ?? '';
    } on DioException {
      return '';
    }
  }

  /// Resolves a `RATING`-type notification's `refId` (a rating id, not a
  /// recipe id) to the recipe it's on, via `GET /api/v1/recipe-ratings/{id}`.
  Future<String> getRatingRecipeId(String ratingId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.recipeRatings}/$ratingId');
      return (res.data!['data'] as Map<String, dynamic>)['recipeId'] as String? ?? '';
    } on DioException {
      return '';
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
  Future<bool> toggleBookmark(String recipeId, {String? recommId}) async {
    try {
      await _ensureBookmarksLoaded(force: true);
      final existingId = _bookmarkIdByRecipe[recipeId];
      if (existingId != null) {
        await _dio.delete<void>('${ApiConstants.recipeBookmarks}/$existingId');
        _bookmarkIdByRecipe.remove(recipeId);
        return false;
      }
      try {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiConstants.recipeBookmarks,
          data: {'recipeId': recipeId, if (recommId != null) 'recommId': recommId},
        );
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
  /// There's no server-side aggregate, so this averages + buckets
  /// client-side from one oversized page (`size: _ratingsPageSize`) rather
  /// than a count-then-refetch round trip — `totalElements` on that same
  /// response already gives the exact count.
  Future<RecipeRatingStats> getRatingStats(String recipeId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeRatings}/recipe/$recipeId',
        queryParameters: {'size': _ratingsPageSize},
      );
      final page = res.data!['data'] as Map<String, dynamic>;
      final total = (page['totalElements'] as num?)?.toInt() ?? 0;
      if (total == 0) return RecipeRatingStats.empty;

      final content = page['content'] as List? ?? const [];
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
  Future<void> submitRating(String recipeId, int score, {String? recommId}) async {
    try {
      final existing = await getMyRating(recipeId);
      final data = {'recipeId': recipeId, 'score': score, if (recommId != null) 'recommId': recommId};
      if (existing != null) {
        await _dio.put<void>('${ApiConstants.recipeRatings}/${existing.id}', data: data);
      } else {
        await _dio.post<void>(ApiConstants.recipeRatings, data: data);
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
  /// (linked by `parentId`), so — same oversized-single-page approach as
  /// [getRatingStats], since there's no way to request "just the top-level
  /// ones plus their replies" — this fetches one page (`size:
  /// _ratingsPageSize`) and builds the reply tree client-side. Top-level
  /// comments are newest-first; replies within a comment are oldest-first
  /// (natural reading order). [_getMyUserId] is independent of the comments
  /// fetch, so both run concurrently.
  Future<List<Comment>> getComments(String recipeId) async {
    try {
      final myUserIdFuture = _getMyUserId();
      final res = await _dio.get<Map<String, dynamic>>(
        '${ApiConstants.recipeComments}/recipe/$recipeId',
        queryParameters: {'size': _ratingsPageSize, 'sort': 'createdAt,asc'},
      );
      final page = res.data!['data'] as Map<String, dynamic>;
      final content = page['content'] as List? ?? const [];
      if (content.isEmpty) return const [];
      final myUserId = await myUserIdFuture;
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
