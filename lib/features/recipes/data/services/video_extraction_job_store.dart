import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An extraction job this device started and whose outcome the customer
/// hasn't seen yet.
class TrackedExtractionJob {
  const TrackedExtractionJob({
    required this.jobId,
    required this.fileName,
    required this.startedAt,
    this.mediaId,
    this.price,
  });

  factory TrackedExtractionJob.fromJson(Map<String, dynamic> json) => TrackedExtractionJob(
    jobId: json['jobId'] as String,
    fileName: json['fileName'] as String? ?? 'Video',
    startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '') ?? DateTime.now(),
    mediaId: json['mediaId'] as String?,
    price: json['price'] as int?,
  );

  final String jobId;
  final String fileName;

  /// Device clock. The BE's `createdAt` carries no time zone.
  final DateTime startedAt;

  /// Lets a failed job be retried without uploading the video again.
  final String? mediaId;
  final int? price;

  Map<String, dynamic> toJson() => {
    'jobId': jobId,
    'fileName': fileName,
    'startedAt': startedAt.toIso8601String(),
    'mediaId': mediaId,
    'price': price,
  };
}

/// Keeps unfinished extraction jobs across app restarts, one list per account
/// (the BE has no "my jobs" endpoint). A job is removed once its result has
/// been shown.
class VideoExtractionJobStore {
  VideoExtractionJobStore._();

  static final instance = VideoExtractionJobStore._();

  /// Bumped on every write so lists on screen can reload.
  final changes = ValueNotifier<int>(0);

  static String _key(String userId) => 'video_extraction_jobs_$userId';

  Future<List<TrackedExtractionJob>> list(String userId) async {
    if (userId.isEmpty) return [];
    final prefs = await SharedPreferences.getInstance();
    final jobs = <TrackedExtractionJob>[];
    for (final raw in prefs.getStringList(_key(userId)) ?? const <String>[]) {
      try {
        jobs.add(TrackedExtractionJob.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {
        // A damaged entry is dropped on the next write.
      }
    }
    return jobs;
  }

  /// Adds [job], or does nothing if its id is already tracked (a re-attached
  /// job keeps the time it was first started).
  Future<void> add(String userId, TrackedExtractionJob job) async {
    if (userId.isEmpty) return;
    final jobs = await list(userId);
    if (jobs.any((j) => j.jobId == job.jobId)) return;
    await _save(userId, [job, ...jobs]);
  }

  Future<void> remove(String userId, String jobId) async {
    if (userId.isEmpty) return;
    final jobs = await list(userId);
    if (!jobs.any((j) => j.jobId == jobId)) return;
    await _save(userId, [...jobs.where((j) => j.jobId != jobId)]);
  }

  Future<void> _save(String userId, List<TrackedExtractionJob> jobs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key(userId), [for (final j in jobs) jsonEncode(j.toJson())]);
    changes.value++;
  }
}
