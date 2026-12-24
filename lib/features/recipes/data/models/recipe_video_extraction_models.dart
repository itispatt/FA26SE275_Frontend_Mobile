/// Models for the "create a recipe from a video" flow:
/// presigned upload (`POST /api/v1/media/videos/presign`, PUT to R2,
/// `POST /api/v1/media/videos/complete`) then
/// `POST /api/v1/recipes/video-extractions` (AI, costs points).
library;

/// Client-side limits, checked before uploading so the customer finds out
/// immediately instead of after a long upload.
///
/// Option B (2026-12-24): the BE accepts at most [maxUploadBytes] (100MB, both
/// the presign check and the AI module's `maxVideoBytes`), but a phone records
/// ~100MB per minute of 1080p. So the picker still accepts up to [maxPickBytes];
/// anything above [maxUploadBytes] must be compressed to 720p first
/// (`VideoCompressionPolicy`), and `RecipeService.uploadVideo` rejects a file
/// that is still too large.
/// Option A (strict, kept for later): set [maxPickBytes] to [maxUploadBytes]
/// and the picker hint to "tối đa 100 MB"; the compressor's mandatory branch
/// then never triggers.
class VideoUploadLimits {
  VideoUploadLimits._();

  /// Largest file the picker accepts (before compression).
  static const maxPickBytes = 250 * 1024 * 1024;

  /// Largest file the BE accepts (after compression).
  static const maxUploadBytes = 100 * 1024 * 1024;

  /// Longest video the BE analyzes (it fails the job as `VIDEO_TOO_LONG`).
  static const maxDurationSeconds = 10 * 60;
  static const allowedExtensions = {'mp4', 'm4v', 'mov', 'webm'};

  /// Null when the length is acceptable or unknown (the BE checks again).
  /// Part of a second over the limit is accepted, like on the BE.
  static String? validateDuration(Duration? duration) =>
      duration != null && duration.inSeconds > maxDurationSeconds ? 'Video dài tối đa 10 phút' : null;

  /// Null when the file is acceptable, otherwise the Vietnamese reason.
  static String? validate({required String fileName, required int bytes}) {
    final dot = fileName.lastIndexOf('.');
    final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
    if (!allowedExtensions.contains(ext)) return 'Chỉ hỗ trợ video MP4, MOV, WebM.';
    if (bytes > maxPickBytes) return 'Video tối đa 250MB (video này ${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB).';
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

  bool get isPending => status == 'PENDING';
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

  /// Nothing to say: a `POST` failure the BE documents no rule for, or a job
  /// that is still running.
  unstated,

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
    this.isStillRunning = false,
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

  /// Polling gave up but the job hasn't failed: check again with `GET`.
  final bool isStillRunning;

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
          message: 'Video quá nặng, hãy chọn video dưới 100MB.',
          // 413 from the POST: not charged. On a FAILED job: refunded.
          points: statusCode == 413 ? PointsOutcome.notCharged : PointsOutcome.refunded,
          needsReupload: true,
        );
      case 'VIDEO_TOO_LONG':
        // Only ever on a FAILED job: the BE learns the length after the POST.
        return VideoExtractionException(
          statusCode: statusCode,
          code: code,
          message: 'Video dài quá 10 phút, hãy chọn video ngắn hơn.',
          points: PointsOutcome.refunded,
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
      // A FAILED job (no status code) is always refunded unless it is
      // `NOT_A_RECIPE` / `AI_REFUSED`.
      points: statusCode == null ? PointsOutcome.refunded : PointsOutcome.unstated,
      canRetry: true,
    );
  }

  @override
  String toString() => message;
}

/// How much a [RecipeQualityWarning] needs checking, from its type:
/// `ESTIMATED` (the AI guessed the value) → [high], `MISMATCH` /
/// `UNIT_MISMATCH` (the video contradicts itself) → [medium], `MISSING`
/// (the video never says) → [info].
enum WarningSeverity { high, medium, info }

/// One `quality.warnings[]` item the BE recorded when it saved a recipe
/// extracted from a video. Display-only; every field but [type] may be
/// missing (the BE leaves null fields out).
class RecipeQualityWarning {
  const RecipeQualityWarning({
    required this.type,
    required this.message,
    this.recipeIngredientId,
    this.steps = const [],
  });

  factory RecipeQualityWarning.fromJson(Map<String, dynamic> json) => RecipeQualityWarning(
    type: json['type'] as String? ?? '',
    recipeIngredientId: json['recipeIngredientId'] as String?,
    steps: [
      for (final s in json['steps'] is List ? json['steps'] as List : const [])
        if (s is num) s.toInt(),
    ],
    message: json['message'] as String? ?? '',
  );

  /// `MISMATCH` / `UNIT_MISMATCH` / `MISSING` / `ESTIMATED`.
  final String type;

  /// The `recipe.ingredients[].id` it belongs to; null when it isn't about
  /// one ingredient (or that row was since removed).
  final String? recipeIngredientId;

  /// `steps[].stepNumber` it concerns; empty when not tied to a step.
  final List<int> steps;

  /// Vietnamese sentence, shown as is.
  final String message;

  WarningSeverity get severity => switch (type) {
    'ESTIMATED' => WarningSeverity.high,
    'MISMATCH' || 'UNIT_MISMATCH' => WarningSeverity.medium,
    _ => WarningSeverity.info,
  };

  /// Short badge text.
  String get label => switch (type) {
    'ESTIMATED' => 'AI ước lượng, nên kiểm tra',
    'MISMATCH' => 'Video có số không khớp',
    'UNIT_MISMATCH' => 'Đơn vị không quy đổi được',
    _ => 'Video không nói rõ',
  };

  /// Shorter text for a step's ingredient chip.
  String get chipLabel => switch (type) {
    'ESTIMATED' => 'AI ước lượng',
    'MISMATCH' => 'Sai lệch',
    'UNIT_MISMATCH' => 'Khác đơn vị',
    _ => 'Chưa rõ lượng',
  };
}

/// `quality.summary`: how many values of the recipe the video gave, the AI
/// estimated, or nobody knows. Sums the system worked out aren't counted.
class RecipeQualitySummary {
  const RecipeQualitySummary({required this.fromVideo, required this.estimated, required this.missing});

  /// Null when absent (recipes made before the BE recorded it) or empty.
  static RecipeQualitySummary? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    int count(String key) => (json[key] as num?)?.toInt() ?? 0;
    final summary = RecipeQualitySummary(
      fromVideo: count('fromVideo'),
      estimated: count('estimated'),
      missing: count('missing'),
    );
    return summary.total == 0 ? null : summary;
  }

  final int fromVideo;
  final int estimated;
  final int missing;

  int get total => fromVideo + estimated + missing;
}

/// One `quality.evidence[]` item: what the video showed or said, and when.
class RecipeQualityEvidence {
  const RecipeQualityEvidence({required this.channel, this.at, this.text});

  factory RecipeQualityEvidence.fromJson(Map<String, dynamic> json) => RecipeQualityEvidence(
    channel: json['channel'] as String? ?? '',
    at: json['at'] as String?,
    text: json['text'] as String?,
  );

  /// `SPEECH` / `ON_SCREEN_TEXT` / `VISUAL`.
  final String channel;

  /// `mm:ss`, for reference only.
  final String? at;
  final String? text;
}

/// One `quality.sources[]` item: where in the video a value came from. Only
/// `GET .../recipes/{id}/quality` returns them (not the job result).
class RecipeQualitySource {
  const RecipeQualitySource({
    required this.field,
    required this.source,
    this.recipeIngredientId,
    this.step,
    this.channels = const [],
    this.from,
    this.to,
    this.evidence = const [],
  });

  factory RecipeQualitySource.fromJson(Map<String, dynamic> json) => RecipeQualitySource(
    field: json['field'] as String? ?? '',
    source: json['source'] as String? ?? '',
    recipeIngredientId: json['recipeIngredientId'] as String?,
    step: (json['step'] as num?)?.toInt(),
    channels: [
      for (final c in json['channels'] is List ? json['channels'] as List : const [])
        if (c is String) c,
    ],
    from: json['from'] as String?,
    to: json['to'] as String?,
    evidence: [
      for (final e in json['evidence'] is List ? json['evidence'] as List : const [])
        if (e is Map<String, dynamic>) RecipeQualityEvidence.fromJson(e),
    ],
  );

  /// `SERVINGS` / `INGREDIENT_QUANTITY` / `STEP_INSTRUCTION` /
  /// `STEP_DURATION` / `STEP_INGREDIENT_QUANTITY`.
  final String field;

  /// `FROM_VIDEO` / `ESTIMATED`.
  final String source;
  final String? recipeIngredientId;
  final int? step;

  /// `STEP_INSTRUCTION` only.
  final List<String> channels;
  final String? from;
  final String? to;

  /// Every field other than `STEP_INSTRUCTION`: at most one per channel.
  final List<RecipeQualityEvidence> evidence;
}

/// `quality` of a recipe extracted from a video (job result, or
/// `GET .../recipes/{id}/quality`). Recipes made before the BE recorded it
/// have no [summary] and empty lists.
class RecipeQuality {
  const RecipeQuality({this.summary, this.warnings = const [], this.sources = const []});

  static const empty = RecipeQuality();

  static RecipeQuality fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return empty;
    return RecipeQuality(
      summary: RecipeQualitySummary.fromJson(json['summary']),
      warnings: [
        for (final w in json['warnings'] is List ? json['warnings'] as List : const [])
          if (w is Map<String, dynamic>) RecipeQualityWarning.fromJson(w),
      ],
      sources: [
        for (final s in json['sources'] is List ? json['sources'] as List : const [])
          if (s is Map<String, dynamic>) RecipeQualitySource.fromJson(s),
      ],
    );
  }

  final RecipeQualitySummary? summary;
  final List<RecipeQualityWarning> warnings;
  final List<RecipeQualitySource> sources;

  /// True when the BE recorded anything, i.e. the recipe came from a video.
  bool get hasContent => summary != null || warnings.isNotEmpty || sources.isNotEmpty;

  /// The source of one value: `SERVINGS` (no id, no step),
  /// `INGREDIENT_QUANTITY` (id), `STEP_INSTRUCTION` / `STEP_DURATION` (step)
  /// or `STEP_INGREDIENT_QUANTITY` (id + step). Null when not recorded.
  RecipeQualitySource? source(String field, {String? recipeIngredientId, int? step}) {
    for (final s in sources) {
      if (s.field == field && s.recipeIngredientId == recipeIngredientId && s.step == step) return s;
    }
    return null;
  }
}

/// [RecipeQuality.warnings] grouped by ingredient row. The others (servings,
/// step durations, removed ingredients) aren't listed: the page marks those
/// values as "Chưa rõ" where they appear.
class RecipeExtractionWarnings {
  RecipeExtractionWarnings(this.all, {required Set<String> ingredientIds}) {
    for (final w in all) {
      final id = w.recipeIngredientId;
      if (id != null && ingredientIds.contains(id)) (byIngredient[id] ??= []).add(w);
    }
  }

  static final empty = RecipeExtractionWarnings(const [], ingredientIds: const {});

  final List<RecipeQualityWarning> all;
  final Map<String, List<RecipeQualityWarning>> byIngredient = {};

  bool get isEmpty => all.isEmpty;

  /// Not tied to an ingredient: the recipe's times.
  Iterable<RecipeQualityWarning> get _timeWarnings => all.where((w) => w.recipeIngredientId == null);

  /// Steps whose duration the AI estimated.
  Set<int> get estimatedTimeSteps => {
    for (final w in _timeWarnings)
      if (w.type == 'ESTIMATED') ...w.steps,
  };

  /// The video's total time differs from the steps' sum.
  List<RecipeQualityWarning> get totalTimeMismatches =>
      [for (final w in _timeWarnings) if (w.type == 'MISMATCH') w];

  List<RecipeQualityWarning> forIngredient(String? recipeIngredientId) =>
      recipeIngredientId == null ? const [] : byIngredient[recipeIngredientId] ?? const [];

  /// [forIngredient]'s warnings that concern [stepNumber] (or no step at all).
  List<RecipeQualityWarning> forStepIngredient(String? recipeIngredientId, int stepNumber) => [
    for (final w in forIngredient(recipeIngredientId))
      if (w.steps.isEmpty || w.steps.contains(stepNumber)) w,
  ];
}
