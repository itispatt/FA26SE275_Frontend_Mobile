import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fa26se275_mobile/features/recipes/data/services/recipe_video_compressor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:v_video_compressor/v_video_compressor.dart';
import 'package:v_video_compressor/v_video_compressor_platform_interface.dart';

const _mb = 1024 * 1024;

class _FakePlatform extends VVideoCompressorPlatform {
  int durationMs = 50000;

  /// Null behaves like Android after a cancel: the future never completes.
  int? outputBytes = 10 * _mb;
  bool fails = false;
  VVideoCompressQuality quality = VVideoCompressQuality.medium;
  int compressCalls = 0;
  int cancelCalls = 0;
  final started = Completer<void>();

  @override
  Future<VVideoInfo?> getVideoInfo(String videoPath) async => VVideoInfo(
    path: videoPath,
    name: 'video.mov',
    fileSizeBytes: 0,
    durationMillis: durationMs,
    width: 1920,
    height: 1080,
  );

  @override
  Future<VVideoCompressionResult?> compressVideo(
    String videoPath,
    VVideoCompressionConfig config, {
    void Function(double progress)? onProgress,
  }) async {
    compressCalls++;
    final out = File('${config.outputPath}/out.mp4')..createSync();
    onProgress?.call(0.5);
    if (!started.isCompleted) started.complete();
    if (fails) return null;
    final size = outputBytes;
    if (size == null) return Completer<VVideoCompressionResult?>().future;
    _resize(out, size);
    return VVideoCompressionResult(
      originalVideo: (await getVideoInfo(videoPath))!,
      compressedFilePath: out.path,
      originalSizeBytes: 0,
      compressedSizeBytes: size,
      compressionRatio: 0,
      timeTaken: 0,
      quality: quality,
      originalResolution: '',
      compressedResolution: '',
      spaceSaved: 0,
    );
  }

  @override
  Future<void> cancelCompression() async => cancelCalls++;
}

void _resize(File file, int bytes) {
  final raf = file.openSync(mode: FileMode.write);
  raf.truncateSync(bytes);
  raf.closeSync();
}

void main() {
  group('VideoCompressionPolicy', () {
    bool worthwhile(int mb, Duration d) => VideoCompressionPolicy.isWorthwhile(bytes: mb * _mb, duration: d);

    test('compresses only when enough is saved', () {
      expect(worthwhile(100, const Duration(seconds: 50)), isTrue);
      expect(worthwhile(60, const Duration(minutes: 3)), isTrue);
      expect(worthwhile(100, const Duration(minutes: 8)), isFalse);
    });

    test('over the 100MB upload limit, compresses whenever the output should fit', () {
      // 150MB, 8 min: saves < 30% of nothing in particular, but can't be uploaded as is.
      expect(worthwhile(150, const Duration(minutes: 8)), isTrue);
      expect(VideoCompressionPolicy.isRequired(bytes: 150 * _mb, duration: const Duration(minutes: 8)), isTrue);
      // 120MB, 9 min: 720p would still be ~105MB, so the size check fails fast instead.
      expect(VideoCompressionPolicy.isRequired(bytes: 120 * _mb, duration: const Duration(minutes: 9)), isFalse);
      expect(worthwhile(120, const Duration(minutes: 9)), isFalse);
    });

    test('skips small files and unknown durations', () {
      expect(worthwhile(15, const Duration(seconds: 5)), isFalse);
      expect(worthwhile(100, Duration.zero), isFalse);
    });
  });

  group('RecipeVideoCompressor', () {
    late _FakePlatform platform;
    late Directory temp;
    late File source;

    setUp(() {
      platform = _FakePlatform();
      VVideoCompressorPlatform.instance = platform;
      temp = Directory.systemTemp.createTempSync('compressor_test_');
      source = File('${temp.path}/source.mov')..createSync();
      _resize(source, 100 * _mb);
    });
    tearDown(() => temp.deleteSync(recursive: true));

    RecipeVideoCompressor build({Duration timeout = const Duration(seconds: 5)}) =>
        RecipeVideoCompressor(tempDirectory: () async => temp, timeout: timeout);
    Iterable<Directory> leftovers() => temp.listSync().whereType<Directory>();

    test('returns the compressed file and deletes it on dispose', () async {
      final compressor = build();
      final progress = <double>[];
      var starts = 0;
      final path = await compressor.compress(
        source.path,
        cancelToken: CancelToken(),
        onStart: () => starts++,
        onProgress: progress.add,
      );
      expect(File(path!).lengthSync(), 10 * _mb);
      expect(starts, 1);
      expect(progress, [0.5]);
      await compressor.dispose();
      expect(leftovers(), isEmpty);
      expect(source.existsSync(), isTrue);
    });

    test('does not start when it would not help', () async {
      platform.durationMs = const Duration(minutes: 8).inMilliseconds;
      var starts = 0;
      expect(await build().compress(source.path, cancelToken: CancelToken(), onStart: () => starts++), isNull);
      expect(platform.compressCalls, 0);
      expect(starts, 0);
    });

    test('falls back to the original when the result is unusable', () async {
      final cases = <void Function()>[
        () => platform.outputBytes = 100 * _mb,
        () => platform.outputBytes = 0,
        () => platform.quality = VVideoCompressQuality.veryLow,
        () => platform.fails = true,
      ];
      for (final arrange in cases) {
        platform = _FakePlatform();
        VVideoCompressorPlatform.instance = platform;
        arrange();
        expect(await build().compress(source.path, cancelToken: CancelToken()), isNull);
        expect(platform.compressCalls, 1);
        expect(leftovers(), isEmpty);
      }
    });

    test('gives up after the timeout', () async {
      platform.outputBytes = null;
      final compressor = build(timeout: const Duration(milliseconds: 50));
      expect(await compressor.compress(source.path, cancelToken: CancelToken()), isNull);
      expect(platform.cancelCalls, 1);
      expect(leftovers(), isEmpty);
    });

    test('returns as soon as it is cancelled, even if the plugin never does', () async {
      platform.outputBytes = null;
      final cancel = CancelToken();
      final pending = build(timeout: const Duration(minutes: 5)).compress(source.path, cancelToken: cancel);
      await platform.started.future;
      cancel.cancel();
      expect(await pending.timeout(const Duration(seconds: 2)), isNull);
      expect(platform.cancelCalls, 1);
      expect(leftovers(), isEmpty);
    });
  });
}
