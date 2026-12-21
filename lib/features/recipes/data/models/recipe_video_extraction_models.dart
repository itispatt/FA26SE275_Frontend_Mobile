/// Models for the "create a recipe from a video" flow:
/// `POST /api/v1/media/videos` (upload) then
/// `POST /api/v1/recipes/video-extractions` (AI, costs points).
library;

/// Client-side limits, checked before uploading so the customer finds out
/// immediately instead of after a long upload. 100MB is both the BE's
/// multipart cap and the AI module's `maxVideoBytes`.
class VideoUploadLimits {
  VideoUploadLimits._();

  static const maxBytes = 100 * 1024 * 1024;
  static const allowedExtensions = {'mp4', 'm4v', 'mov', 'webm'};

  /// Null when the file is acceptable, otherwise the Vietnamese reason.
  static String? validate({required String fileName, required int bytes}) {
    final dot = fileName.lastIndexOf('.');
    final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
    if (!allowedExtensions.contains(ext)) return 'Chỉ hỗ trợ video MP4, MOV, WebM.';
    if (bytes > maxBytes) return 'Video tối đa 100MB (video này ${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB).';
    return null;
  }
}

/// One extraction job as returned by `POST /recipes/video-extractions` (202)
/// and `GET /recipes/video-extractions/jobs/{jobId}` (the `data` envelope).
/// Any status other than `SUCCEEDED`/`FAILED` (`PENDING`, `PROCESSING`, ...)
/// counts as still running.
class ExtractionJob {
  const ExtractionJob({
    required this.jobId,
    required this.status,
    this.errorCode,
    this.errorMessage,
    this.reused = false,
    this.result,
  });

  factory ExtractionJob.fromJson(Map<String, dynamic> json) => ExtractionJob(
    jobId: json['jobId'] as String,
    status: (json['status'] as String?) ?? 'PENDING',
    errorCode: json['errorCode'] as String?,
    errorMessage: json['errorMessage'] as String?,
    reused: json['reused'] == true,
    result: json['result'] as Map<String, dynamic>?,
  );

  final String jobId;
  final String status;
  final String? errorCode;
  final String? errorMessage;

  /// POST only: an earlier job for the same `mediaId` was returned, so no
  /// points were charged again.
  final bool reused;

  /// `{recipe, discrepancies, sourceStats}`, only when [isSucceeded].
  final Map<String, dynamic>? result;

  bool get isSucceeded => status == 'SUCCEEDED';
  bool get isFailed => status == 'FAILED';
  bool get isFinished => isSucceeded || isFailed;
}

/// What happened to the customer's points when a call failed — drives the
/// wording of the error screen, since the doc's refund rules differ per code.
enum PointsOutcome {
  /// Failed before points were deducted (validation, upload, 402, ...).
  notCharged,

  /// Deducted, then refunded because the failure was on the AI/BE side.
  refunded,

  /// Deducted and kept: `NOT_A_RECIPE` / `AI_REFUSED`.
  kept,

  /// Can't tell — the connection dropped or the client timed out while the
  /// BE may still have finished (and charged). See [VideoExtractionException.isConnectionLost].
  unknown,
}

/// Thrown by `RecipeService.uploadVideo` / `RecipeService.extractRecipeFromVideo`.
/// Branch on [code] (stable), never on [message].
class VideoExtractionException implements Exception {
  const VideoExtractionException({
    required this.message,
    this.statusCode,
    this.code,
    this.points = PointsOutcome.notCharged,
    this.canRetry = false,
    this.needsReupload = false,
    this.isConnectionLost = false,
    this.isUnmapped = false,
  });

  final String message;
  final int? statusCode;
  final String? code;
  final PointsOutcome points;

  /// Retrying the extraction with the same `mediaId` makes sense.
  final bool canRetry;

  /// The uploaded media is unusable — the customer must pick/upload again.
  final bool needsReupload;

  /// No HTTP response at all: the BE may still have created the recipe, so
  /// the UI must point at "Của tôi" before offering another (paid) attempt.
  final bool isConnectionLost;

  /// No case below matched, so [message] is generic and the error is logged.
  final bool isUnmapped;

  bool get isInsufficientPoints => code == 'INSUFFICIENT_POINTS';
  bool get isFeatureDisabled => code == 'EXTRACTION_NOT_CONFIGURED';

  /// Maps a failed extraction response per the BE integration guide's table.
  factory VideoExtractionException.fromExtraction({
    int? statusCode,
    String? code,
    Duration? retryAfter,
  }) {
    switch (code) {
      case 'MEDIA_NOT_VIDEO':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'File đã chọn không phải video.',
          needsReupload: true,
        );
      case 'INSUFFICIENT_POINTS':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Bạn không đủ điểm thưởng để dùng tính năng này.',
        );
      case 'MEDIA_ACCESS_DENIED':
        // The media must have been uploaded by this same account.
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Video này không phải do bạn tải lên, hãy tải lại video.',
          needsReupload: true,
        );
      case 'MEDIA_NOT_FOUND':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Không tìm thấy video đã tải lên, hãy tải lại.',
          needsReupload: true,
        );
      case 'CUSTOMER_PROFILE_NOT_FOUND':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Bạn cần hoàn thiện hồ sơ khách hàng trước khi dùng tính năng này.',
        );
      case 'VIDEO_TOO_LARGE':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Video quá lớn để phân tích, hãy chọn video ngắn hơn.',
          needsReupload: true,
        );
      case 'UNSUPPORTED_VIDEO_TYPE':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Chỉ hỗ trợ video MP4, MOV, WebM.',
          needsReupload: true,
        );
      case 'VIDEO_NOT_READABLE':
        // 422 from the POST: rejected before charging. On a FAILED job (no
        // status code): charged, then refunded.
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Không đọc được video trên máy chủ, hãy tải lại video.',
          points: statusCode == 422 ? PointsOutcome.notCharged : PointsOutcome.refunded,
          needsReupload: true,
        );
      case 'NOT_A_RECIPE':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Video này không phải hướng dẫn làm bánh. Hãy chọn video khác.',
          points: PointsOutcome.kept,
          needsReupload: true,
        );
      case 'AI_REFUSED':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'AI không thể phân tích video này, hãy dùng video khác.',
          points: PointsOutcome.kept,
          needsReupload: true,
        );
      case 'AI_QUOTA_EXCEEDED':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Hệ thống AI đang hết lượt xử lý, vui lòng thử lại sau.',
          points: PointsOutcome.refunded,
          canRetry: true,
        );
      case 'AI_INVALID_RESPONSE':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'AI trả về kết quả không hợp lệ.',
          points: PointsOutcome.refunded,
          canRetry: true,
        );
      case 'AI_UNAVAILABLE':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'AI đang quá tải, vui lòng thử lại sau ít phút.',
          points: PointsOutcome.refunded,
          canRetry: true,
        );
      case 'AI_TIMEOUT':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'AI xử lý quá lâu. Hãy thử lại hoặc dùng video ngắn hơn.',
          points: PointsOutcome.refunded,
          canRetry: true,
        );
      case 'EXTRACTION_BUSY':
        // 503 from the POST: the BE already refunded.
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: retryAfter == null
              ? 'Hệ thống đang bận xử lý nhiều video, vui lòng thử lại sau vài phút.'
              : 'Hệ thống đang bận, thử lại sau ${(retryAfter.inSeconds / 60).ceil()} phút.',
          points: PointsOutcome.refunded,
          canRetry: true,
        );
      case 'JOB_NOT_FOUND':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Không tìm thấy tác vụ xử lý video này.',
          points: PointsOutcome.unknown,
          isConnectionLost: true,
        );
      case 'EXTRACTION_FAILED':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Có lỗi hệ thống khi trích xuất công thức, vui lòng thử lại.',
          points: PointsOutcome.refunded,
          canRetry: true,
        );
      case 'EXTRACTION_NOT_CONFIGURED':
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Tính năng trích xuất công thức từ video tạm thời chưa khả dụng.',
        );
    }
    switch (statusCode) {
      case 401:
      case 403:
        return VideoExtractionException(
          statusCode: statusCode,
          message: 'Phiên đăng nhập đã hết hạn hoặc tài khoản không có quyền dùng tính năng này.',
        );
      case 400:
        return VideoExtractionException(
          statusCode: statusCode,
          message: 'Yêu cầu không hợp lệ.',
          isUnmapped: true,
          needsReupload: true,
        );
      // A gateway/proxy cutting the connection (504/524 without a BE `code`)
      // means the BE may still be working and charge — same as no response.
      case 502:
      case 504:
      case 524:
        return VideoExtractionException(
          statusCode: statusCode,
          message: 'Mất kết nối với máy chủ trong lúc AI đang xử lý.',
          points: PointsOutcome.unknown,
          isConnectionLost: true,
        );
    }
    return VideoExtractionException(
      statusCode: statusCode,
      code: code,
      message: 'Đã xảy ra lỗi khi trích xuất công thức.',
      isUnmapped: true,
      points: PointsOutcome.refunded,
      canRetry: true,
    );
  }

  @override
  String toString() => message;
}

/// How sure the BE is that a [RecipeExtractionDiscrepancy] is a real mistake,
/// from its `cause`: `AI_ESTIMATE` (an AI-estimated/converted number is
/// involved) → [high], `VIDEO_INCONSISTENT` (the video contradicts itself)
/// → [medium], none (`MISSING_DATA`) → [info].
enum DiscrepancySeverity { high, medium, info }

/// One `RecipeExtractionDiscrepancy` the BE recorded when it saved a recipe
/// extracted from a video: a mismatch between a stated total and the sum of
/// the steps, or a number the video never gave. Display-only.
class RecipeExtractionDiscrepancy {
  const RecipeExtractionDiscrepancy({
    required this.type,
    required this.message,
    this.cause,
    this.targetKey,
    this.recipeIngredientId,
    this.statedValue,
  });

  factory RecipeExtractionDiscrepancy.fromJson(Map<String, dynamic> json) => RecipeExtractionDiscrepancy(
    type: json['type'] as String? ?? '',
    cause: json['cause'] as String?,
    targetKey: json['targetKey'] as String?,
    recipeIngredientId: json['recipeIngredientId'] as String?,
    statedValue: json['statedValue'] as num?,
    message: json['message'] as String? ?? '',
  );

  static List<RecipeExtractionDiscrepancy> listFromJson(Object? json) => [
    for (final e in json is List ? json : const [])
      if (e is Map<String, dynamic>) RecipeExtractionDiscrepancy.fromJson(e),
  ];

  /// `INGREDIENT_QUANTITY` / `PREP_TIME` / `COOK_TIME` / `TOTAL_TIME` / `MISSING_DATA`.
  final String type;

  /// `AI_ESTIMATE` / `VIDEO_INCONSISTENT`; null for `MISSING_DATA`.
  final String? cause;

  /// Set when the discrepancy belongs to one ingredient (`i1`, `i2`, ...).
  final String? targetKey;

  /// The `recipe.ingredients[].id` it belongs to; null when that row was
  /// since edited/removed (while [targetKey] is still set).
  final String? recipeIngredientId;

  /// The number the video itself stated (ingredient total or minutes); null
  /// when it never said one. For an ingredient's `MISSING_DATA` a null here
  /// means the saved total is only the sum of the steps that gave an amount.
  final num? statedValue;

  /// Vietnamese sentence, shown as is.
  final String message;

  bool get isMissingData => type == 'MISSING_DATA';

  /// Ingredient total is incomplete: some steps had no amount and the video
  /// never stated a total, so the BE saved only the known steps' sum.
  bool get isPartialTotal => isMissingData && targetKey != null && statedValue == null;
  bool get isTime => type == 'PREP_TIME' || type == 'COOK_TIME' || type == 'TOTAL_TIME';

  DiscrepancySeverity get severity => switch (cause) {
    'AI_ESTIMATE' => DiscrepancySeverity.high,
    'VIDEO_INCONSISTENT' => DiscrepancySeverity.medium,
    _ => DiscrepancySeverity.info,
  };
}

/// [RecipeExtractionDiscrepancy] list grouped by where the UI shows it.
class RecipeExtractionWarnings {
  RecipeExtractionWarnings(this.all) {
    for (final d in all) {
      switch (d.type) {
        case 'PREP_TIME':
          prepTime.add(d);
        case 'COOK_TIME':
          cookTime.add(d);
        case 'TOTAL_TIME':
          totalTime.add(d);
        case 'INGREDIENT_QUANTITY' || 'MISSING_DATA':
          final ingredientId = d.recipeIngredientId;
          if (ingredientId != null) {
            (byIngredient[ingredientId] ??= []).add(d);
          } else if (d.targetKey != null) {
            orphan.add(d);
          } else {
            missingStepTime.add(d);
          }
      }
    }
  }

  static final empty = RecipeExtractionWarnings(const []);

  final List<RecipeExtractionDiscrepancy> all;
  final Map<String, List<RecipeExtractionDiscrepancy>> byIngredient = {};
  final List<RecipeExtractionDiscrepancy> prepTime = [];
  final List<RecipeExtractionDiscrepancy> cookTime = [];
  final List<RecipeExtractionDiscrepancy> totalTime = [];

  /// `MISSING_DATA` not tied to an ingredient: some steps have no duration.
  final List<RecipeExtractionDiscrepancy> missingStepTime = [];

  /// Tied to an ingredient row that was since edited or removed.
  final List<RecipeExtractionDiscrepancy> orphan = [];

  bool get isEmpty => all.isEmpty;

  List<RecipeExtractionDiscrepancy> forIngredient(String? recipeIngredientId) =>
      recipeIngredientId == null ? const [] : byIngredient[recipeIngredientId] ?? const [];

  List<RecipeExtractionDiscrepancy> get time => [...prepTime, ...cookTime, ...totalTime];

  int get ingredientCount => all.where((d) => d.type == 'INGREDIENT_QUANTITY').length;
  int get timeCount => all.where((d) => d.isTime).length;
  int get missingCount => all.where((d) => d.isMissingData).length;
}
