import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fa26se275_mobile/core/api/recipe_service.dart';
import 'package:fa26se275_mobile/features/recipes/data/models/recipe_video_extraction_models.dart';
import 'package:fa26se275_mobile/features/recipes/data/services/video_extraction_job_store.dart';

import 'helpers/fake_dio.dart';

Map<String, dynamic> _job(String status, {String? errorCode}) => {
  'jobId': 'job-1',
  'status': status,
  'errorCode': errorCode,
  'reused': false,
};

VideoExtractionException _failedJob(String code) => VideoExtractionException.fromExtraction(code: code);

RecipeService _service(FakeHttpAdapter adapter) =>
    RecipeService.withDio(fakeDio(adapter))..jobPollInterval = Duration.zero;

void main() {
  test('a video up to 10:00 (and a fraction) passes, 10:01 does not, unknown passes', () {
    expect(VideoUploadLimits.validateDuration(const Duration(minutes: 10)), isNull);
    expect(VideoUploadLimits.validateDuration(const Duration(minutes: 10, milliseconds: 900)), isNull);
    expect(VideoUploadLimits.validateDuration(const Duration(minutes: 10, seconds: 1)), 'Video dài tối đa 10 phút');
    expect(VideoUploadLimits.validateDuration(null), isNull);
  });

  test('failed-job codes: refund wording and whether the same video can be retried', () {
    final tooLong = _failedJob('VIDEO_TOO_LONG');
    expect(tooLong.canRetry, isFalse);
    expect(tooLong.points, PointsOutcome.refunded);
    expect(_failedJob('VIDEO_TOO_LARGE').points, PointsOutcome.refunded);
    expect(_failedJob('NOT_A_RECIPE').points, PointsOutcome.kept);
    expect(_failedJob('AI_REFUSED').points, PointsOutcome.kept);
    expect(_failedJob('SOMETHING_NEW').points, PointsOutcome.refunded);
    expect(
      VideoExtractionException.fromExtraction(statusCode: 500, code: 'SOMETHING_NEW').points,
      PointsOutcome.unstated,
    );
  });

  test('watching a job only GETs, rides out server errors and reports each state', () async {
    final answers = [
      apiOk(_job('PENDING')),
      apiError('X', status: 503),
      apiOk(_job('PROCESSING')),
      apiOk(_job('FAILED', errorCode: 'VIDEO_TOO_LONG')),
    ];
    final adapter = FakeHttpAdapter((_) => answers.removeAt(0));
    final states = <String>[];

    await expectLater(
      _service(adapter).watchExtractionJob('job-1', onUpdate: (job) => states.add(job.status)),
      throwsA(isA<VideoExtractionException>().having((e) => e.code, 'code', 'VIDEO_TOO_LONG')),
    );
    expect(states, ['PENDING', 'PROCESSING', 'FAILED']);
    expect(adapter.requests.map((r) => r.method).toSet(), {'GET'});
  });

  test('giving up says the job is still running, not failed', () async {
    final service = _service(FakeHttpAdapter((_) => apiOk(_job('PROCESSING'))))..jobPollCeiling = Duration.zero;
    await expectLater(
      service.watchExtractionJob('job-1', initial: ExtractionJob.fromJson(_job('PENDING'))),
      throwsA(isA<VideoExtractionException>().having((e) => e.isStillRunning, 'isStillRunning', isTrue)),
    );
  });

  test('tracked jobs are kept per account and removed once', () async {
    SharedPreferences.setMockInitialValues({});
    final store = VideoExtractionJobStore.instance;
    final job = TrackedExtractionJob(
      jobId: 'job-1',
      fileName: 'a.mp4',
      startedAt: DateTime(2026),
      mediaId: 'm',
      price: 5,
    );
    await store.add('user-a', job);
    await store.add('user-a', job);

    expect((await store.list('user-a')).single.price, 5);
    expect(await store.list('user-b'), isEmpty);
    await store.remove('user-a', 'job-1');
    expect(await store.list('user-a'), isEmpty);
  });
}
