import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/api/recipe_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../data/models/recipe_video_extraction_models.dart';
import '../../data/services/video_extraction_job_store.dart';

/// The customer's extraction jobs whose outcome hasn't been seen yet, shown
/// above "Của tôi". Polls with `GET` only while one is still running.
class TrackedExtractionJobs extends StatefulWidget {
  const TrackedExtractionJobs({super.key, required this.onOpen, required this.onFinished});

  final ValueChanged<TrackedExtractionJob> onOpen;

  /// A job just succeeded, so the recipe list is out of date.
  final VoidCallback onFinished;

  @override
  State<TrackedExtractionJobs> createState() => _TrackedExtractionJobsState();
}

class _TrackedExtractionJobsState extends State<TrackedExtractionJobs> {
  static const _refreshInterval = Duration(seconds: 15);

  final _recipeService = RecipeService();
  final _store = VideoExtractionJobStore.instance;

  List<TrackedExtractionJob> _jobs = [];

  /// jobId -> last status read; missing while unknown.
  final Map<String, String> _status = {};
  Timer? _timer;
  bool _loading = false;

  /// A write happened while loading, so load once more.
  bool _stale = false;

  @override
  void initState() {
    super.initState();
    _store.changes.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    _store.changes.removeListener(_reload);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_loading) {
      _stale = true;
      return;
    }
    _loading = true;
    _timer?.cancel();
    var running = false;
    try {
      final userId = await _recipeService.currentUserId();
      final jobs = await _store.list(userId);
      if (!mounted) return;
      // One that left the list was opened and finished: the recipes may have changed.
      final gone = _jobs.any((old) => !jobs.any((j) => j.jobId == old.jobId));
      setState(() => _jobs = jobs);
      if (gone) widget.onFinished();
      for (final job in jobs) {
        final previous = _status[job.jobId];
        if (previous == 'SUCCEEDED' || previous == 'FAILED') continue;
        try {
          final current = await _recipeService.getExtractionJob(job.jobId);
          if (!mounted) return;
          setState(() => _status[job.jobId] = current.status);
          if (current.isSucceeded && previous != null) widget.onFinished();
          running |= !current.isFinished;
        } on VideoExtractionException catch (e) {
          if (e.code == 'JOB_NOT_FOUND') {
            await _store.remove(userId, job.jobId);
          } else {
            running = true;
          }
        }
      }
    } catch (_) {
      // Offline or signed out: try again with the next reload.
      running = _jobs.isNotEmpty;
    } finally {
      _loading = false;
      if (mounted) {
        if (_stale) {
          _stale = false;
          unawaited(_reload());
        } else if (running) {
          _timer = Timer(_refreshInterval, _reload);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_jobs.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 180),
      child: ListView.separated(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(AppSpacing.base, 0, AppSpacing.base, AppSpacing.sm),
        itemCount: _jobs.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) => _tile(context, _jobs[index]),
      ),
    );
  }

  Widget _tile(BuildContext context, TrackedExtractionJob job) {
    final theme = Theme.of(context).textTheme;
    final (label, icon, color) = switch (_status[job.jobId]) {
      'PENDING' => ('Đang chờ xử lý', Icons.hourglass_empty, AppColors.primary),
      'PROCESSING' => ('AI đang phân tích video', Icons.auto_awesome, AppColors.primary),
      'SUCCEEDED' => ('Đã xong, chạm để xem công thức', Icons.check_circle_outline, AppColors.success),
      'FAILED' => ('Không trích xuất được, chạm để xem lý do', Icons.error_outline, AppColors.destructive),
      _ => ('Chạm để kiểm tra lại', Icons.sync, AppColors.primary),
    };
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        minTileHeight: 56,
        leading: Icon(icon, color: color),
        title: Text(label, style: theme.titleSmall),
        subtitle: Text(job.fileName, style: theme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => widget.onOpen(job),
      ),
    );
  }
}
