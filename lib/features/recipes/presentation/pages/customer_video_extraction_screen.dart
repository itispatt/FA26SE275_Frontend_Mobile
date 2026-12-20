import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/api/loyalty_service.dart';
import '../../../../core/api/recipe_service.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../data/models/recipe_video_extraction_models.dart';
import '../../data/services/recipe_video_compressor.dart';
import 'customer_recipe_detail_screen.dart' show FullRecipeDetail;

/// What the customer picked in the "Trích xuất từ video" sheet (already validated
/// against [VideoUploadLimits] and confirmed against the points price).
class VideoExtractionRequest {
  const VideoExtractionRequest({required this.path, required this.fileName, required this.price});

  final String path;
  final String fileName;

  /// `recipeVideoPrice` from the loyalty balance, for the retry confirmation.
  /// Null if the balance couldn't be loaded.
  final int? price;
}

/// How [CustomerVideoExtractionScreen] was left without producing a recipe —
/// popped back to the recipes list, which acts on it.
enum VideoExtractionExit {
  /// Reload "Của tôi" (the BE may have created a recipe anyway).
  refreshList,

  /// Reopen the video picker sheet.
  pickAnotherVideo,
}

enum _Phase { optimizing, uploading, extracting, failed }

/// Full-screen flow: shrink the video if that saves upload time, then
/// `POST /media/videos` → `POST /recipes/video-extractions`
/// (202 + job) → polling `GET .../jobs/{jobId}`. The BE runs the AI job in the
/// background and de-duplicates by `mediaId`, so this screen:
/// - keeps the uploaded `mediaId` so a retry doesn't re-upload (resubmitting
///   it re-attaches to the running/succeeded job without charging twice),
/// - lets the customer leave while it runs: the recipe still lands in "Của tôi",
/// - ignores transient network errors while polling.
/// On success it replaces itself with the new recipe's detail screen.
class CustomerVideoExtractionScreen extends StatefulWidget {
  const CustomerVideoExtractionScreen({super.key, required this.request});

  final VideoExtractionRequest request;

  @override
  State<CustomerVideoExtractionScreen> createState() => _CustomerVideoExtractionScreenState();
}

class _CustomerVideoExtractionScreenState extends State<CustomerVideoExtractionScreen> {
  static const _messages = [
    'AI đang xem video của bạn…',
    'Đang nhận diện nguyên liệu…',
    'Đang ghi lại dụng cụ cần dùng…',
    'Đang chia nhỏ các bước thực hiện…',
    'Video dài có thể mất vài phút, đừng tắt ứng dụng nhé…',
  ];

  final _recipeService = RecipeService();
  final _loyaltyService = LoyaltyService();
  final _compressor = RecipeVideoCompressor();

  _Phase _phase = _Phase.uploading;
  double _optimizeProgress = 0;
  double _uploadProgress = 0;
  CancelToken? _uploadCancel;
  String? _mediaId;

  /// Null until compression was attempted, so a failed upload doesn't redo it.
  ({String path, String fileName})? _uploadFile;
  VideoExtractionException? _error;
  int? _balanceAfter;

  Timer? _ticker;
  int _elapsedSeconds = 0;

  /// Redraws the countdown while retrying is blocked by `EXTRACTION_BUSY`.
  Timer? _busyTicker;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _busyTicker?.cancel();
    _uploadCancel?.cancel();
    _compressor.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_mediaId == null && !await _upload()) return;
    await _extract();
  }

  Future<bool> _upload() async {
    final cancel = CancelToken();
    setState(() {
      _phase = _Phase.uploading;
      _uploadProgress = 0;
      _error = null;
      _uploadCancel = cancel;
    });
    try {
      final file = _uploadFile ??= await _optimize(cancel);
      if (!mounted || cancel.isCancelled) return false;
      setState(() => _phase = _Phase.uploading);
      final id = await _recipeService.uploadVideo(
        file.path,
        fileName: file.fileName,
        cancelToken: cancel,
        onProgress: (p) {
          if (mounted) setState(() => _uploadProgress = p);
        },
      );
      _mediaId = id;
      _compressor.dispose();
      return mounted;
    } on VideoExtractionException catch (e) {
      if (mounted) _fail(e, refreshBalance: false);
      return false;
    } on DioException {
      // Cancelled by leaving the screen.
      return false;
    } finally {
      _uploadCancel = null;
    }
  }

  /// The compressed file, or the original when compressing doesn't help.
  Future<({String path, String fileName})> _optimize(CancelToken cancel) async {
    final VideoExtractionRequest(:path, :fileName) = widget.request;
    final compressed = await _compressor.compress(
      path,
      cancelToken: cancel,
      onStart: () {
        if (!mounted) return;
        setState(() {
          _phase = _Phase.optimizing;
          _optimizeProgress = 0;
        });
      },
      onProgress: (p) {
        if (mounted) setState(() => _optimizeProgress = p);
      },
    );
    if (compressed == null) return (path: path, fileName: fileName);
    // The output is always MP4, and the BE labels the video by its extension.
    return (path: compressed, fileName: fileName.replaceFirst(RegExp(r'\.[^.]*$'), '.mp4'));
  }

  Future<void> _extract() async {
    setState(() {
      _phase = _Phase.extracting;
      _error = null;
      _elapsedSeconds = 0;
    });
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
    try {
      final done = await _recipeService.extractRecipeFromVideo(_mediaId!, shouldStop: () => !mounted);
      _ticker?.cancel();
      if (done == null || !mounted) return;
      final recipe = done.recipe;
      final price = widget.request.price;
      // A reused job was already charged by the earlier call.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            price == null || done.reused
                ? 'Đã trích xuất công thức cá nhân từ video'
                : 'Đã trích xuất công thức cá nhân, đã dùng $price điểm',
          ),
        ),
      );
      // The extraction response already carries the full `RecipeResponse`
      // (tools/ingredients/steps) — don't refetch it on the detail screen.
      context.pushReplacement(
        RoutePaths.customerRecipeDetail,
        extra: FullRecipeDetail(recipe, discrepancies: done.discrepancies, fromVideoExtraction: true),
      );
    } on VideoExtractionException catch (e) {
      _ticker?.cancel();
      if (mounted) _fail(e, refreshBalance: true);
    }
  }

  void _fail(VideoExtractionException e, {required bool refreshBalance}) {
    setState(() {
      _phase = _Phase.failed;
      _error = e;
      _balanceAfter = null;
    });
    if (refreshBalance) _refreshBalance();
    _busyTicker?.cancel();
    if (e.code == 'EXTRACTION_BUSY') {
      _busyTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (_recipeService.extractionBusyRemaining == Duration.zero) timer.cancel();
        if (mounted) setState(() {});
      });
    }
  }

  /// Refunds/charges just happened server-side, so show the real balance.
  Future<void> _refreshBalance() async {
    try {
      final balance = await _loyaltyService.getBalance();
      if (mounted) setState(() => _balanceAfter = balance.balance);
    } catch (_) {
      // Non-critical.
    }
  }

  /// A retry after a failed job is a new paid job — reconfirm the price first.
  /// After a lost connection the BE returns the existing job instead, so
  /// [confirm] is false there.
  Future<void> _retryExtraction({bool confirm = true}) async {
    if (!confirm) return _extract();
    final price = widget.request.price;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thử lại?'),
        content: Text(
          '${price == null ? 'Lần thử này sẽ trừ điểm thưởng.' : 'Lần thử này sẽ trừ $price điểm.'} '
          'Nếu video không phải hướng dẫn làm bánh, điểm sẽ không được hoàn.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Huỷ')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Thử lại')),
        ],
      ),
    );
    if (ok == true && mounted) await _extract();
  }

  Future<void> _retryUpload() async {
    if (await _upload()) await _extract();
  }

  void _exit(VideoExtractionExit exit) => context.pop(exit);

  Future<void> _confirmLeave() async {
    final optimizing = _phase == _Phase.optimizing;
    final uploading = optimizing || _phase == _Phase.uploading;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          optimizing
              ? 'Huỷ xử lý video?'
              : uploading
              ? 'Huỷ tải video?'
              : 'AI đang xử lý',
        ),
        content: Text(
          uploading
              ? 'Chưa có điểm nào bị trừ. Bạn có thể chọn lại video sau.'
              : 'AI vẫn tiếp tục xử lý ở nền. Công thức sẽ xuất hiện trong mục "Của tôi" khi xong.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Ở lại')),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              optimizing
                  ? 'Huỷ xử lý'
                  : uploading
                  ? 'Huỷ tải lên'
                  : 'Thoát',
            ),
          ),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    _uploadCancel?.cancel();
    _exit(VideoExtractionExit.refreshList);
  }

  @override
  Widget build(BuildContext context) {
    final failed = _phase == _Phase.failed;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (failed) {
          _exit(VideoExtractionExit.refreshList);
        } else {
          _confirmLeave();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Trích xuất công thức từ video'),
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: Icon(failed ? Icons.arrow_back : Icons.close),
            tooltip: failed ? 'Quay lại' : 'Đóng',
            onPressed: failed ? () => _exit(VideoExtractionExit.refreshList) : _confirmLeave,
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: switch (_phase) {
              _Phase.optimizing => _buildProgress(
                icon: Icons.movie_filter_outlined,
                title: 'Đang tối ưu video…',
                progress: _optimizeProgress,
                note: 'Giảm dung lượng để tải lên nhanh hơn. Chưa trừ điểm ở bước này.',
              ),
              _Phase.uploading => _buildProgress(
                icon: Icons.cloud_upload_outlined,
                title: 'Đang tải video lên…',
                progress: _uploadProgress,
                note: 'Chưa trừ điểm ở bước này.',
              ),
              _Phase.extracting => _buildExtracting(),
              _Phase.failed => _buildFailed(_error!),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildProgress({
    required IconData icon,
    required String title,
    required double progress,
    required String note,
  }) {
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 56, color: AppColors.primary),
        const SizedBox(height: AppSpacing.base),
        Text(title, style: theme.titleMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(widget.request.fileName, style: theme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: AppSpacing.base),
        LinearProgressIndicator(value: progress == 0 ? null : progress),
        const SizedBox(height: AppSpacing.xs),
        Text('${(progress * 100).round()}%', style: theme.bodySmall),
        const SizedBox(height: AppSpacing.lg),
        Text(
          note,
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildExtracting() {
    final theme = Theme.of(context).textTheme;
    final message = _messages[(_elapsedSeconds ~/ 6) % _messages.length];
    final mm = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(width: 56, height: 56, child: CircularProgressIndicator()),
        const SizedBox(height: AppSpacing.lg),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Text(message, key: ValueKey(message), style: theme.titleMedium, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Đã chờ $mm:$ss', style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground)),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Thường mất 30 giây đến vài phút. Bạn có thể thoát, công thức sẽ xuất hiện trong "Của tôi" khi xong.',
          style: theme.bodySmall?.copyWith(color: AppColors.mutedForeground),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  String _countdown(Duration left) {
    final seconds = (left.inMilliseconds / 1000).ceil();
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Widget _buildFailed(VideoExtractionException e) {
    final theme = Theme.of(context).textTheme;
    final (title, icon) = switch (e) {
      _ when e.isConnectionLost => ('Chưa rõ kết quả', Icons.wifi_off),
      _ when e.isInsufficientPoints => ('Không đủ điểm thưởng', Icons.toll_outlined),
      _ when e.isFeatureDisabled => ('Tạm thời chưa khả dụng', Icons.block),
      _ when e.code == 'NOT_A_RECIPE' => ('Không phải video làm bánh', Icons.videocam_off_outlined),
      _ => ('Không thể trích xuất công thức', Icons.error_outline),
    };
    final pointsLine = switch (e.points) {
      PointsOutcome.notCharged => 'Bạn chưa bị trừ điểm.',
      PointsOutcome.refunded => 'Điểm đã được hoàn lại.',
      PointsOutcome.kept => 'Điểm đã trừ cho lần này sẽ không được hoàn.',
      PointsOutcome.unknown => 'Công thức có thể đã được trích xuất và điểm có thể đã bị trừ.',
    };
    final pointsColor = e.points == PointsOutcome.kept || e.points == PointsOutcome.unknown
        ? AppColors.destructive
        : AppColors.success;

    final actions = <Widget>[];
    void add(Widget w) => actions
      ..add(w)
      ..add(const SizedBox(height: AppSpacing.sm));

    if (e.isConnectionLost) {
      add(AppButton(label: 'Xem công thức của tôi', onPressed: () => _exit(VideoExtractionExit.refreshList)));
      if (_mediaId != null) {
        add(
          AppButton(
            label: 'Thử lại',
            variant: AppButtonVariant.outline,
            onPressed: () => _retryExtraction(confirm: false),
          ),
        );
      }
    } else if (_mediaId == null && !e.isFeatureDisabled) {
      // Upload itself failed — free to retry.
      if (e.statusCode == null) add(AppButton(label: 'Thử tải lại', onPressed: _retryUpload));
      add(
        AppButton(
          label: 'Chọn video khác',
          variant: e.statusCode == null ? AppButtonVariant.outline : AppButtonVariant.primary,
          onPressed: () => _exit(VideoExtractionExit.pickAnotherVideo),
        ),
      );
    } else if (e.isInsufficientPoints) {
      add(
        AppButton(
          label: 'Xem lịch sử điểm',
          onPressed: () => context.push(RoutePaths.customerLoyaltyHistory).then((_) => _refreshBalance()),
        ),
      );
    } else if (e.code == 'CUSTOMER_PROFILE_NOT_FOUND') {
      add(AppButton(label: 'Hoàn thiện hồ sơ', onPressed: () => context.go(RoutePaths.customerProfile)));
    } else if (!e.isFeatureDisabled) {
      final wait = _recipeService.extractionBusyRemaining;
      final blocked = wait > Duration.zero;
      // AppButton looks the same without onPressed, so dim it explicitly.
      Widget gate(Widget button) => blocked ? Opacity(opacity: 0.5, child: button) : button;
      if (e.canRetry && _mediaId != null) {
        add(
          gate(
            AppButton(
              label: blocked ? 'Thử lại sau ${_countdown(wait)}' : 'Thử lại',
              onPressed: blocked ? null : _retryExtraction,
            ),
          ),
        );
      }
      add(
        gate(
          AppButton(
            label: 'Chọn video khác',
            variant: e.canRetry ? AppButtonVariant.outline : AppButtonVariant.primary,
            onPressed: blocked ? null : () => _exit(VideoExtractionExit.pickAnotherVideo),
          ),
        ),
      );
    }
    add(
      AppButton(
        label: 'Đóng',
        variant: AppButtonVariant.ghost,
        onPressed: () => _exit(VideoExtractionExit.refreshList),
      ),
    );

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(icon, size: 56, color: AppColors.destructive),
        const SizedBox(height: AppSpacing.base),
        Text(title, style: theme.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.sm),
        Text(e.message, style: theme.bodyMedium, textAlign: TextAlign.center),
        if (e.isConnectionLost) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Thử lại sẽ nhận lại đúng lần xử lý trước, không bị trừ điểm hai lần.',
            style: theme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          pointsLine,
          style: theme.bodySmall?.copyWith(color: pointsColor),
          textAlign: TextAlign.center,
        ),
        if (_balanceAfter != null)
          Text('Số dư hiện tại: $_balanceAfter điểm', style: theme.bodySmall, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.lg),
        ...actions,
      ],
    );
  }
}
