import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import '../network/api_error.dart';
import '../network/api_error_messages.dart';
import '../network/dio_client.dart';
import '../../features/recipes/domain/entities/comment.dart';
import '../../features/recipes/domain/entities/recipe.dart';
import '../../features/recipes/data/models/recipe_search_model.dart';
import '../../features/recipes/data/models/recipes_response.dart';
import '../../features/recipes/data/models/recipe_recommendation_response.dart';
import '../../features/recipes/data/models/recipe_suggestion_models.dart';
import '../../features/recipes/data/models/recipe_video_extraction_models.dart';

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

  @visibleForTesting
  RecipeService.withDio(this._dio);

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

  /// Number of saved recipes: the server's `totalElements` from each load
  /// (not the cache's length, which stops at one page), then nudged by every
  /// change made here. Null until the first successful load.
  ValueListenable<int?> get bookmarkCount => _bookmarkCount;
  final _bookmarkCount = ValueNotifier<int?>(null);
  int _bookmarkTotal = 0;

  void _publishBookmarkTotal(int total) => _bookmarkCount.value = _bookmarkTotal = total < 0 ? 0 : total;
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
    _bookmarkTotal = 0;
    _bookmarkCount.value = null;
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

  /// Recipe categories for the filter sheet; empty if they couldn't be loaded.
  Future<List<({String id, String name})>> getCategories() async {
    await _ensureCategoriesLoaded();
    return [for (final e in _categoryNameById.entries) (id: e.key, name: e.value)];
  }

  /// Real backend call to `GET /api/v1/recipes/search`. `recipeStatus` is
  /// `PUBLISHED` for the customer-facing browse/search screen — drafts belong
  /// to the baker-staff authoring flow, not here. With [personalOnly] it is
  /// `PERSONAL` scoped to the signed-in user (recipes saved from AI video
  /// extraction). [excludeMyAllergens] drops rows containing an allergen the
  /// signed-in customer declared. [vegetarianOnly] keeps recipes whose
  /// ingredients are all tagged vegetarian; the backend never applies the
  /// customer's saved diet here by itself.
  Future<RecipesResponse> search({
    String? query,
    RecipeDifficulty? difficulty,
    String? userId,
    bool personalOnly = false,
    String? categoryId,
    bool oldestFirst = false,
    bool excludeMyAllergens = false,
    bool vegetarianOnly = false,
    int page = 0,
    int size = 30,
  }) async {
    try {
      await Future.wait([_ensureBookmarksLoaded(), _ensureCategoriesLoaded()]);
      if (personalOnly) {
        // The current BE already limits PERSONAL to the caller's own recipes.
        // userId is still sent on purpose: an older deployment doesn't, and
        // would leak other users' personal recipes into this list.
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
          if (categoryId != null) 'categoryId': categoryId,
          'sort': oldestFirst ? 'createdAt,asc' : 'createdAt,desc',
          // Only takes effect with a CUSTOMER token that has allergens declared.
          if (excludeMyAllergens) 'excludeMyAllergens': true,
          if (vegetarianOnly) 'vegetarianOnly': true,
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
      throw Exception(apiFailureMessage('Không thể tải công thức', e));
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
      throw Exception(apiFailureMessage('Không thể tìm nguyên liệu', e));
    }
  }

  /// Real backend call to `POST /recipe-suggestions/images/recognize`
  /// (multipart, field `file`). Costs loyalty points and one of 5
  /// daily-quota slots — see [_recognitionErrorMessage] for how 402/429 etc.
  /// surface to the user.
  ///
  /// The backend can take ~55s (up to 10s waiting for an AI slot + 45s for the
  /// AI), so the shared 15s receive timeout would give up on a scan the
  /// backend still finishes and charges for. A receive timeout past this
  /// longer one is reported as [RecipeSuggestionApiException.clientTimeout].
  Future<IngredientImageRecognitionResult> recognizeIngredientImage(File image) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.recipeSuggestionImageRecognize,
        data: FormData.fromMap({'file': await MultipartFile.fromFile(image.path)}),
        options: Options(sendTimeout: const Duration(seconds: 30), receiveTimeout: const Duration(seconds: 70)),
      );
      return IngredientImageRecognitionResult.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.receiveTimeout) {
        throw const RecipeSuggestionApiException(
          null,
          'Chưa nhận được kết quả nhận diện. Lần quét này có thể đã được tính điểm, hãy xem lịch sử điểm trước khi quét lại.',
          code: RecipeSuggestionApiException.clientTimeout,
        );
      }
      throw RecipeSuggestionApiException(
        e.response?.statusCode,
        _recognitionErrorMessage(e),
        code: backendErrorCode(e),
      );
    }
  }

  /// Real backend call to `DELETE /api/v1/recipes/{id}/permanent` — the only
  /// delete a customer may call, and only on their own PERSONAL recipe (the
  /// plain `DELETE /recipes/{id}` soft delete is staff-only).
  Future<void> deleteRecipe(String id) async {
    try {
      await _dio.delete<void>('${ApiConstants.recipes}/$id/permanent');
      final wasBookmarked = _bookmarkIdByRecipe.remove(id) != null;
      if (_bookmarksLoaded && wasBookmarked) _publishBookmarkTotal(_bookmarkTotal - 1);
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không thể xoá công thức', e));
    }
  }

  /// `GET /api/v1/recipes/{id}/export-pdf`. Throws an [Exception] with a
  /// Vietnamese message.
  Future<({Uint8List bytes, String fileName})> exportRecipePdf(String id) async {
    try {
      final res = await _dio.get<List<int>>(
        '${ApiConstants.recipes}/$id/export-pdf',
        // The BE fetches step images first (up to 20s), past the 15s default.
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(seconds: 60)),
      );
      return (bytes: Uint8List.fromList(res.data!), fileName: _pdfFileName(res.headers.value('content-disposition')));
    } on DioException catch (e) {
      throw Exception(switch ((e.response?.statusCode, _bytesErrorCode(e))) {
        (_, 'RECIPE_NOT_FOUND') || (404, _) => 'Không tìm thấy công thức hoặc bạn không có quyền tải.',
        (401, _) => 'Phiên đăng nhập đã hết hạn.',
        (null, _) => 'Không thể tải PDF, hãy kiểm tra kết nối mạng.',
        _ => 'Không tạo được file PDF, vui lòng thử lại.',
      });
    }
  }

  /// The BE builds the name without diacritics, so it is safe as a path
  /// segment once any separator is stripped.
  String _pdfFileName(String? disposition) {
    final value = disposition ?? '';
    final encoded = RegExp(r"filename\*=UTF-8''([^;]+)", caseSensitive: false).firstMatch(value)?.group(1);
    final plain = RegExp(r'filename="?([^";]+)"?', caseSensitive: false).firstMatch(value)?.group(1);
    final name = encoded != null ? Uri.decodeComponent(encoded) : plain;
    final safe = name?.replaceAll(RegExp(r'[/\\]'), '').trim();
    return safe == null || safe.isEmpty ? 'recipe.pdf' : safe;
  }

  /// With [ResponseType.bytes] the error body arrives as bytes too.
  String? _bytesErrorCode(DioException e) {
    final data = e.response?.data;
    if (data is! List<int>) return null;
    try {
      final json = jsonDecode(utf8.decode(data));
      return json is Map && json['code'] is String ? json['code'] as String : null;
    } on FormatException {
      return null;
    }
  }

  /// Set once the BE answers `EXTRACTION_NOT_CONFIGURED` (feature off / no
  /// API key), so the "Trích xuất từ video" entry point can be disabled for the rest
  /// of the session instead of letting the customer hit the same wall again.
  bool videoExtractionUnavailable = false;

  /// Used when `EXTRACTION_BUSY` comes without a readable `Retry-After`.
  static const _defaultBusyRetryAfter = Duration(seconds: 120);

  DateTime? _extractionBusyUntil;

  /// Time left before another extraction may be submitted after
  /// `EXTRACTION_BUSY`; zero when not blocked. In memory only.
  Duration get extractionBusyRemaining {
    final left = _extractionBusyUntil?.difference(DateTime.now());
    return left == null || left.isNegative ? Duration.zero : left;
  }

  /// Plain client for the presigned R2 PUT: no base URL, no auth/cookie
  /// interceptors (R2 rejects extra headers such as `Authorization`).
  static final Dio _storageDio = Dio();

  /// Presigned video upload; returns the media id to pass to
  /// [extractRecipeFromVideo]:
  /// 1. `POST /media/videos/presign` with the exact size → a 10-minute R2 URL;
  /// 2. PUT the raw file there with exactly the returned `Content-Type`;
  /// 3. `POST /media/videos/complete`, retried on a network error or 5xx
  ///    (the uploaded file stays valid for the same `uploadId`).
  /// No points are involved yet, so [cancelToken] can safely abort it.
  Future<String> uploadVideo(
    String path, {
    required String fileName,
    void Function(double progress)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final file = File(path);
    final size = await file.length();
    // Option B: the picker allows up to 250MB and the compressor is expected
    // to bring it under the BE's 100MB; this catches the cases it couldn't.
    if (size > VideoUploadLimits.maxUploadBytes) {
      throw const VideoExtractionException(
        code: 'FILE_TOO_LARGE',
        message: 'Video quá dài, sau khi nén vẫn lớn hơn 100MB. Hãy cắt ngắn video rồi thử lại.',
        needsReupload: true,
      );
    }

    final String uploadId;
    final String uploadUrl;
    final String contentType;
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.mediaVideosPresign,
        data: {'fileName': fileName, 'contentType': _videoContentType(fileName), 'size': size},
        cancelToken: cancelToken,
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      uploadId = data['uploadId'] as String;
      uploadUrl = data['uploadUrl'] as String;
      contentType = data['contentType'] as String;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw _videoUploadError(e);
    }

    try {
      await _storageDio.put<void>(
        uploadUrl,
        data: file.openRead(),
        cancelToken: cancelToken,
        onSendProgress: onProgress == null ? null : (sent, _) => onProgress(sent / size),
        // Up to 100MB over mobile data; the URL only has to be *started*
        // within its 10 minutes.
        options: Options(
          headers: {Headers.contentTypeHeader: contentType, Headers.contentLengthHeader: size},
          sendTimeout: const Duration(minutes: 20),
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      // R2 answers in XML, not the BE envelope; a 403 means an expired URL or
      // a type/size mismatch, so the whole upload has to start over.
      final status = e.response?.statusCode;
      throw VideoExtractionException(
        statusCode: status,
        message: status == null
            ? 'Không thể tải video lên, hãy kiểm tra kết nối mạng.'
            : 'Tải video lên không thành công, vui lòng thử lại.',
        needsReupload: true,
      );
    }

    for (var attempt = 0; ; attempt++) {
      try {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiConstants.mediaVideosComplete,
          data: {'uploadId': uploadId},
          cancelToken: cancelToken,
          // The BE checks the file and copies it to the public bucket.
          options: Options(receiveTimeout: const Duration(minutes: 2)),
        );
        return (res.data!['data'] as Map<String, dynamic>)['id'] as String;
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) rethrow;
        final status = e.response?.statusCode;
        if ((status != null && status < 500) || attempt >= 2) throw _videoUploadError(e);
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  /// The BE falls back to the extension when this is null, and lets `.mov`
  /// win over `video/mp4`.
  static String? _videoContentType(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return switch (dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase()) {
      'mp4' || 'm4v' => 'video/mp4',
      'mov' => 'video/quicktime',
      'webm' => 'video/webm',
      _ => null,
    };
  }

  /// Presign / complete failures (BE envelope).
  VideoExtractionException _videoUploadError(DioException e) {
    final status = e.response?.statusCode;
    final message = switch (status) {
      413 => 'Video quá lớn (tối đa 100MB).',
      415 => 'Chỉ hỗ trợ video MP4, MOV, WebM.',
      null => 'Không thể tải video lên, hãy kiểm tra kết nối mạng.',
      _ => switch (_backendCode(e)) {
        'FILE_TOO_LARGE' => 'Video quá lớn (tối đa 100MB).',
        'FILE_REQUIRED' || 'FILE_READ_FAILED' => 'Không đọc được video, hãy chọn video khác.',
        'VIDEO_UPLOAD_NOT_FOUND' => 'Không tìm thấy video vừa tải lên, vui lòng thử lại.',
        _ => apiFailureMessage('Không thể tải video lên', e),
      },
    };
    return VideoExtractionException(statusCode: status, code: _backendCode(e), message: message, needsReupload: true);
  }

  /// Poll cadence / ceiling for an extraction job. The BE fails a job after
  /// 30 min in the queue or 30 min running (checked each minute), so 62 min is
  /// the longest one can legitimately stay unfinished.
  @visibleForTesting
  Duration jobPollInterval = const Duration(seconds: 4);
  @visibleForTesting
  Duration jobPollCeiling = const Duration(minutes: 62);

  /// `POST /api/v1/recipes/video-extractions` answers 202 right away with a
  /// job; the AI work runs in the background and is polled via
  /// `GET .../jobs/{jobId}`. Resubmitting the same `mediaId` while a job is
  /// running or succeeded returns that job (`reused`) without charging again,
  /// so a retry after a dropped connection is safe. Validation, 402 and
  /// `EXTRACTION_BUSY` errors come back from the POST itself.
  /// The media must have been uploaded by the same user (403
  /// `MEDIA_ACCESS_DENIED` otherwise).
  Future<ExtractionJob> startRecipeExtraction(String mediaId) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(ApiConstants.recipeVideoExtractions, data: {'mediaId': mediaId});
      return ExtractionJob.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _extractionError(e);
    }
  }

  /// The signed-in user's id, empty if the BE doesn't say.
  Future<String> currentUserId() => _getMyUserId();

  Future<ExtractionJob> _fetchJob(String jobId) async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.recipeVideoExtractionJob(jobId));
    return ExtractionJob.fromJson(res.data!['data'] as Map<String, dynamic>);
  }

  /// One `GET .../jobs/{jobId}`.
  Future<ExtractionJob> getExtractionJob(String jobId) async {
    try {
      return await _fetchJob(jobId);
    } on DioException catch (e) {
      throw _extractionError(e);
    }
  }

  /// Starts (or re-attaches to) the job for [mediaId], then follows it with
  /// [watchExtractionJob]. [onStarted] fires once the job id is known, even if
  /// the screen was left meanwhile.
  Future<({Recipe recipe, bool reused, RecipeQuality quality})?> extractRecipeFromVideo(
    String mediaId, {
    void Function(ExtractionJob job)? onStarted,
    void Function(ExtractionJob job)? onUpdate,
    bool Function()? shouldStop,
  }) async {
    final job = await startRecipeExtraction(mediaId);
    onStarted?.call(job);
    return watchExtractionJob(job.jobId, initial: job, onUpdate: onUpdate, shouldStop: shouldStop);
  }

  /// Polls a job until it finishes, with `GET` only (never charges). Returns
  /// null when [shouldStop] turns true; the BE job keeps running. [onUpdate]
  /// gets every state read. Transient poll failures (no response, 429, 5xx)
  /// are ignored; giving up throws with `isStillRunning`.
  Future<({Recipe recipe, bool reused, RecipeQuality quality})?> watchExtractionJob(
    String jobId, {
    ExtractionJob? initial,
    void Function(ExtractionJob job)? onUpdate,
    bool Function()? shouldStop,
  }) async {
    final deadline = DateTime.now().add(jobPollCeiling);
    var job = initial;
    // With nothing read yet, the first GET goes out immediately.
    var wait = initial != null;
    if (job != null) onUpdate?.call(job);
    while (job == null || !job.isFinished) {
      if (DateTime.now().isAfter(deadline)) {
        throw const VideoExtractionException(
          message: 'Công thức vẫn đang được xử lý. Bạn có thể kiểm tra lại ngay hoặc quay lại sau.',
          points: PointsOutcome.unstated,
          isStillRunning: true,
        );
      }
      if (wait) await Future<void>.delayed(jobPollInterval);
      wait = true;
      if (shouldStop?.call() ?? false) return null;
      try {
        job = await _fetchJob(jobId);
        onUpdate?.call(job);
      } on DioException catch (e) {
        final status = e.response?.statusCode;
        if (status == null || status == 429 || status >= 500) continue;
        throw _extractionError(e);
      }
    }
    if (job.isFailed) {
      throw _extractionError(null, code: job.errorCode, jobMessage: job.errorMessage);
    }
    if (shouldStop?.call() ?? false) return null;
    final result = job.result;
    if (result == null) {
      // SUCCEEDED but the recipe has since been deleted. Resubmitting starts
      // a new paid job.
      throw const VideoExtractionException(
        message: 'Công thức trích xuất từ video này đã bị xóa.',
        points: PointsOutcome.kept,
        canRetry: true,
      );
    }
    await _ensureCategoriesLoaded();
    final model = RecipeSearchModel.fromJson(result['recipe'] as Map<String, dynamic>);
    return (
      recipe: model.toEntity().copyWith(category: _categoryNameById[model.categoryId] ?? ''),
      reused: initial?.reused ?? false,
      quality: RecipeQuality.fromJson(result['quality']),
    );
  }

  /// `GET /recipes/video-extractions/recipes/{id}/quality` — only the
  /// recipe's owner may call it (403 otherwise), so it is skipped for anyone
  /// else's recipe. Display-only extra: any failure yields [RecipeQuality.empty].
  Future<RecipeQuality> getExtractionQuality(Recipe recipe) async {
    try {
      if (!recipe.isPersonal) {
        final myUserId = await _getMyUserId();
        if (myUserId.isEmpty || recipe.bakerStaffId != myUserId) return RecipeQuality.empty;
      }
      final res = await _dio.get<Map<String, dynamic>>(ApiConstants.recipeExtractionQuality(recipe.id));
      return RecipeQuality.fromJson(res.data?['data']);
    } catch (_) {
      return RecipeQuality.empty;
    }
  }

  VideoExtractionException _extractionError(DioException? e, {String? code, String? jobMessage}) {
    if (e != null && e.response == null) {
      // No answer to the POST: no job id yet, but resubmitting the same
      // `mediaId` is idempotent on the BE.
      return const VideoExtractionException(
        message: 'Mất kết nối trong lúc gửi yêu cầu cho AI.',
        points: PointsOutcome.unknown,
        isConnectionLost: true,
      );
    }
    final errorCode = code ?? (e == null ? null : _backendCode(e));
    Duration? retryAfter;
    if (errorCode == 'EXTRACTION_BUSY') {
      final seconds = int.tryParse(e?.response?.headers.value('retry-after') ?? '');
      retryAfter = seconds != null && seconds > 0 ? Duration(seconds: seconds) : _defaultBusyRetryAfter;
      // Only a refused POST blocks resubmitting; a job that waited too long
      // (`e` is null) can be retried right away.
      if (e != null) _extractionBusyUntil = DateTime.now().add(retryAfter);
    }
    final error = VideoExtractionException.fromExtraction(
      statusCode: e?.response?.statusCode,
      code: errorCode,
      retryAfter: retryAfter,
    );
    if (error.isUnmapped) {
      if (e != null) logUnmappedApiError(e);
      if (jobMessage != null) debugPrint('[apiError] unmapped extraction job code=$errorCode message=$jobMessage');
    }
    if (error.isFeatureDisabled) videoExtractionUnavailable = true;
    return error;
  }

  String? _backendCode(DioException e) {
    final data = e.response?.data;
    return data is Map && data['code'] is String ? data['code'] as String : null;
  }

  /// Vietnamese message per the error `code` `RecipeSuggestionController`'s
  /// image-recognize endpoint returns (several codes share a status, e.g. the
  /// two 503s), since a generic Dio message ("Http status error [429]") isn't
  /// something a customer can act on. Says whether the scan and points were
  /// refunded: 502/503/504 refund them, 422 (AI refused the image) doesn't.
  /// A response without a `code` falls back to its status.
  String _recognitionErrorMessage(DioException e) {
    switch (backendErrorCode(e)) {
      case 'IMAGE_DIMENSIONS_TOO_LARGE':
        return 'Ảnh có độ phân giải quá lớn (tối đa 16 triệu điểm ảnh), hãy chọn ảnh khác.';
      case 'IMAGE_TOO_LARGE':
      case 'UPLOAD_TOO_LARGE':
        return 'Ảnh quá lớn (tối đa 5MB).';
      case 'UNSUPPORTED_IMAGE_TYPE':
        return 'Ảnh phải là JPEG hoặc PNG.';
      case 'IMAGE_REQUIRED':
      case 'INVALID_IMAGE':
      case 'MALFORMED_REQUEST':
        return 'Ảnh không hợp lệ, hãy chọn ảnh khác.';
      case 'INSUFFICIENT_POINTS':
        // Carries `data.required`/`data.balance`.
        return knownApiErrorMessage(e) ?? 'Không đủ điểm thưởng để nhận diện ảnh.';
      case 'IMAGE_RATE_LIMIT_EXCEEDED':
        return 'Bạn đã dùng hết 5 lượt chụp ảnh hôm nay, hãy nhập tay hoặc thử lại sau 0 giờ.';
      case 'VISION_NOT_CONFIGURED':
        return 'Tính năng nhận diện ảnh đang tạm tắt. Bạn có thể nhập tay nguyên liệu.';
      case 'VISION_UNAVAILABLE':
        return 'Dịch vụ nhận diện ảnh đang bận. Bạn đã được hoàn lượt quét và điểm, hãy thử lại sau ít phút.';
      case 'VISION_TIMEOUT':
        return 'Dịch vụ nhận diện ảnh không phản hồi kịp. Bạn đã được hoàn lượt quét và điểm, hãy thử lại.';
      case 'VISION_INVALID_RESPONSE':
        return 'AI trả về kết quả lỗi. Bạn đã được hoàn lượt quét và điểm, hãy thử với ảnh khác.';
      case 'VISION_REFUSED':
        return 'AI không thể xử lý ảnh này, hãy thử ảnh khác. Lượt quét và điểm của lần này đã bị tính.';
    }
    switch (e.response?.statusCode) {
      case 400:
        return backendErrorCode(e) == 'IMAGE_DIMENSIONS_TOO_LARGE'
            ? 'Ảnh có độ phân giải quá lớn (tối đa 16 triệu điểm ảnh), hãy chọn ảnh khác.'
            : 'Ảnh không hợp lệ, hãy chọn ảnh khác.';
      case 402:
        return 'Không đủ điểm thưởng để nhận diện ảnh.';
      case 429:
        return 'Bạn đã dùng hết 5 lượt chụp ảnh hôm nay, hãy nhập tay hoặc thử lại sau 0 giờ.';
      case 413:
        return 'Ảnh quá lớn (tối đa 5MB).';
      case 415:
        return 'Ảnh phải là JPEG hoặc PNG.';
      case 422:
        return 'AI không thể xử lý ảnh này, hãy thử ảnh khác. Lượt quét và điểm của lần này đã bị tính.';
      case 502:
      case 504:
        return 'Dịch vụ nhận diện ảnh không phản hồi kịp. Bạn đã được hoàn lượt quét và điểm, hãy thử lại.';
      case 503:
        return 'Dịch vụ nhận diện ảnh tạm thời không khả dụng, vui lòng thử lại sau hoặc nhập tay.';
      default:
        return apiFailureMessage('Không thể nhận diện ảnh', e);
    }
  }

  /// Real backend call to `POST /recipe-suggestions`, no AI involved. Always
  /// sends the `ingredients` form; an entry without a full amount goes as
  /// `quantity`/`unitId` null, which ranks like the old id-only form. Ids
  /// must be unique there, so duplicates are merged first. A null
  /// [vegetarianOnly] lets the backend follow the customer's saved diet.
  Future<RecipeSuggestionResult> suggestRecipes(
    List<SelectedIngredient> ingredients, {
    int limit = 3,
    bool? vegetarianOnly,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        ApiConstants.recipeSuggestions,
        data: {
          'ingredients': SelectedIngredient.merge(const [], ingredients).map((i) => i.toRequestJson()).toList(),
          'limit': limit,
          if (vegetarianOnly != null) 'vegetarianOnly': vegetarianOnly,
        },
      );
      return RecipeSuggestionResult.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      final message = switch (backendErrorCode(e)) {
        'INVALID_INGREDIENT_AMOUNT' =>
          'Số lượng hoặc đơn vị không hợp lệ: số lượng phải lớn hơn 0, tối đa 100000 và đi kèm đơn vị.',
        _ when e.response?.statusCode == 400 => 'Nguyên liệu đã chọn không hợp lệ, hãy bỏ bớt hoặc chọn lại.',
        _ => apiFailureMessage('Không thể gợi ý công thức', e),
      };
      throw RecipeSuggestionApiException(e.response?.statusCode, message, code: backendErrorCode(e));
    }
  }

  List<MeasurementUnitOption>? _units;

  /// `GET /units?size=100` — published units for the amount pickers, sorted
  /// by name. The endpoint pages (10 rows by default), hence the size.
  /// Cached for the session once loaded.
  Future<List<MeasurementUnitOption>> getUnits() async {
    final cached = _units;
    if (cached != null) return cached;
    try {
      final res = await _dio.get<Map<String, dynamic>>(ApiConstants.units, queryParameters: {'size': 100});
      final page = res.data!['data'] as Map<String, dynamic>;
      final units = (page['content'] as List? ?? const [])
          .map((e) => e as Map<String, dynamic>)
          .map((m) => MeasurementUnitOption(id: m['id'] as String, name: m['name'] as String? ?? ''))
          .toList();
      _units = units;
      return units;
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không tải được danh sách đơn vị', e));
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
      throw Exception(apiFailureMessage('Không thể tải gợi ý công thức', e));
    }
  }

  static const _notificationTargetGone = 'Nội dung của thông báo này không còn tồn tại.';

  /// Resolves a `COMMENT`-type notification's `refId` (a comment id, not a
  /// recipe id) to the recipe it's on, via `GET /api/v1/recipe-comments/{id}`.
  /// Throws (with a user-facing message) when it can't, e.g. the comment was deleted.
  Future<String> getCommentRecipeId(String commentId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.recipeComments}/$commentId');
      final recipeId = (res.data!['data'] as Map<String, dynamic>)['recipeId'] as String? ?? '';
      if (recipeId.isEmpty) throw Exception(_notificationTargetGone);
      return recipeId;
    } on DioException catch (e) {
      // 404: the comment was deleted after the notification was sent.
      if (e.response?.statusCode == 404) throw Exception(_notificationTargetGone);
      throw Exception(apiFailureMessage('Không thể mở nội dung thông báo', e));
    }
  }

  /// Resolves a `RATING`-type notification's `refId` (a rating id, not a
  /// recipe id) to the recipe it's on, via `GET /api/v1/recipe-ratings/{id}`.
  /// Throws (with a user-facing message) when it can't, e.g. the rating was deleted.
  Future<String> getRatingRecipeId(String ratingId) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.recipeRatings}/$ratingId');
      final recipeId = (res.data!['data'] as Map<String, dynamic>)['recipeId'] as String? ?? '';
      if (recipeId.isEmpty) throw Exception(_notificationTargetGone);
      return recipeId;
    } on DioException catch (e) {
      // 404: the rating was deleted after the notification was sent.
      if (e.response?.statusCode == 404) throw Exception(_notificationTargetGone);
      throw Exception(apiFailureMessage('Không thể mở nội dung thông báo', e));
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
        // Newest first — the map keeps this order for [getBookmarked].
        queryParameters: {'size': 500, 'sort': 'createdAt,desc'},
      );
      final page = res.data!['data'] as Map<String, dynamic>;
      final content = page['content'] as List? ?? const [];
      _bookmarkIdByRecipe.clear();
      for (final e in content) {
        final m = e as Map<String, dynamic>;
        _bookmarkIdByRecipe[m['recipeId'] as String] = m['id'] as String;
      }
      _bookmarksLoaded = true;
      // The BE counts only bookmarks of PUBLISHED recipes, same as `content`.
      _publishBookmarkTotal((page['totalElements'] as num?)?.toInt() ?? _bookmarkIdByRecipe.length);
    } on DioException catch (e) {
      if (force) throw Exception(apiFailureMessage('Không thể tải công thức đã lưu', e));
      // Not signed in yet, or a transient failure — leave bookmarks unknown
      // rather than failing the recipe list/detail call that triggered this.
    }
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
        _publishBookmarkTotal(_bookmarkTotal - 1);
        return false;
      }
      try {
        final res = await _dio.post<Map<String, dynamic>>(
          ApiConstants.recipeBookmarks,
          data: {'recipeId': recipeId, if (recommId != null) 'recommId': recommId},
        );
        final created = res.data!['data'] as Map<String, dynamic>;
        _bookmarkIdByRecipe[recipeId] = created['id'] as String;
        _publishBookmarkTotal(_bookmarkTotal + 1);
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
      throw Exception(apiFailureMessage('Không thể cập nhật trạng thái lưu', e));
    }
  }

  /// Real backend call: lists the signed-in customer's bookmarks, then
  /// fetches each bookmarked recipe's full detail (the bookmark row itself
  /// only carries `recipeId`, not the recipe's data). Force-syncs first so
  /// this screen always reflects the server, not whatever the cache held
  /// from earlier in the session.
  ///
  /// Ordered newest bookmark first. A recipe that fails to load (e.g. hidden
  /// between the two calls) is left out instead of failing the whole list.
  Future<List<Recipe>> getBookmarked() async {
    try {
      await _ensureBookmarksLoaded(force: true);
      final recipeIds = _bookmarkIdByRecipe.keys.toList();
      Object? firstError;
      final results = await Future.wait(
        recipeIds.map(
          (id) => getById(id).then<Recipe?>(
            (recipe) => recipe,
            onError: (Object e) {
              firstError ??= e;
              return null;
            },
          ),
        ),
      );
      final recipes = results.whereType<Recipe>().toList();
      // Every load failing points at the network, not at hidden recipes —
      // surface it rather than show an empty "Đã lưu" list.
      final error = firstError;
      if (recipes.isEmpty && error != null) throw error;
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
  ///
  /// The set iterates newest bookmark first.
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
      throw Exception(apiFailureMessage('Không thể gửi đánh giá', e));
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

  /// Real backend calls: `GET /api/v1/recipe-comments/recipe/{recipeId}`
  /// returns root comments only, so the replies of each comment whose
  /// `replyCount > 0` are fetched via `GET /recipe-comments/reply/{parentId}`
  /// (recursively, for replies to replies). Same oversized-single-page
  /// approach as [getRatingStats] (`size: _ratingsPageSize`). A deleted
  /// comment that still has replies comes back with `deleted = true` and a
  /// placeholder `content`. Top-level comments are newest-first; replies
  /// within a comment are oldest-first (natural reading order).
  /// [_getMyUserId] is independent of the comments fetch, so both run
  /// concurrently.
  Future<List<Comment>> getComments(String recipeId) async {
    try {
      final myUserIdFuture = _getMyUserId();
      final roots = await _getCommentPage('${ApiConstants.recipeComments}/recipe/$recipeId');
      if (roots.isEmpty) return const [];
      final myUserId = await myUserIdFuture;

      Future<Comment> withReplies(Map<String, dynamic> json) async {
        final comment = Comment.fromJson(json, myUserId: myUserId);
        if (comment.replyCount == 0) return comment;
        final children = await _getCommentPage('${ApiConstants.recipeComments}/reply/${comment.id}');
        final replies = await Future.wait(children.map(withReplies));
        replies.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return comment.copyWith(replies: replies);
      }

      final topLevel = await Future.wait(roots.map(withReplies));
      topLevel.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return topLevel;
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không thể tải bình luận', e));
    } catch (e) {
      throw Exception('Không thể tải bình luận: $e');
    }
  }

  /// One oversized page of a comment list endpoint, as raw JSON rows.
  Future<List<Map<String, dynamic>>> _getCommentPage(String path) async {
    final res = await _dio.get<Map<String, dynamic>>(
      path,
      queryParameters: {'size': _ratingsPageSize, 'sort': 'createdAt,asc'},
    );
    final page = res.data!['data'] as Map<String, dynamic>;
    return (page['content'] as List? ?? const []).cast<Map<String, dynamic>>();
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
      throw Exception(apiFailureMessage('Không thể đăng bình luận', e));
    }
  }

  /// Real backend call: `PUT /api/v1/recipe-comments/{id}` — the body is
  /// just `{content}` (max 255 chars); only the author (or an ADMIN) may edit,
  /// and a deleted comment can't be edited.
  Future<void> updateComment(String commentId, String content) async {
    try {
      await _dio.put<void>(
        '${ApiConstants.recipeComments}/$commentId',
        data: {'content': content},
      );
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không thể cập nhật bình luận', e));
    }
  }

  /// Real backend call: `DELETE /api/v1/recipe-comments/{id}` — soft delete,
  /// author (or ADMIN) only. A deleted comment that has replies stays in the
  /// list as a placeholder.
  Future<void> deleteComment(String commentId) async {
    try {
      await _dio.delete<void>('${ApiConstants.recipeComments}/$commentId');
    } on DioException catch (e) {
      throw Exception(apiFailureMessage('Không thể xóa bình luận', e));
    }
  }
}
