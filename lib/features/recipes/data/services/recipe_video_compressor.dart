import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' show CancelToken;
import 'package:path_provider/path_provider.dart';
import 'package:v_video_compressor/v_video_compressor.dart';

import '../models/recipe_video_extraction_models.dart';

/// When and how a picked video is shrunk before upload. This only shortens the
/// upload: the AI's own processing time depends on the video's length.
class VideoCompressionPolicy {
  VideoCompressionPolicy._();

  /// Smaller files upload quickly enough as they are.
  static const minBytes = 20 * 1024 * 1024;

  /// Least share of the file the compression must be expected to save.
  static const minSaving = 0.3;

  /// Past this the original is uploaded instead.
  static const timeout = Duration(seconds: 60);

  /// Timeout when the original exceeds the BE's 100MB and so can't be
  /// uploaded as it is: giving up early would only end in an error.
  static const requiredTimeout = Duration(minutes: 3);

  // 720p keeps captions and scale readings legible for the AI.
  static const videoBitrate = 1500000;
  static const audioBitrate = 128000;
  static const frameRate = 30.0;

  static int estimateBytes(Duration duration) =>
      (videoBitrate + audioBitrate) * duration.inMilliseconds ~/ 8000;

  /// Over the BE limit compression is the only way in, as long as the 720p
  /// output is expected to fit; a longer video fails the size check right away
  /// instead of after minutes of encoding.
  static bool isRequired({required int bytes, required Duration duration}) =>
      bytes > VideoUploadLimits.maxUploadBytes &&
      duration > Duration.zero &&
      estimateBytes(duration) <= VideoUploadLimits.maxUploadBytes;

  static bool isWorthwhile({required int bytes, required Duration duration}) =>
      isRequired(bytes: bytes, duration: duration) ||
      (bytes > minBytes && duration > Duration.zero && estimateBytes(duration) <= bytes * (1 - minSaving));
}

/// Length of a picked video, or null when the device can't tell.
Future<Duration?> readVideoDuration(String path) async {
  try {
    final info = await VVideoCompressor().getVideoInfo(path).timeout(const Duration(seconds: 10));
    final millis = info?.durationMillis ?? 0;
    return millis > 0 ? Duration(milliseconds: millis) : null;
  } catch (_) {
    return null;
  }
}

/// Shrinks one video to 720p with the device's encoder. Create one per upload
/// and [dispose] it once the file is no longer needed.
class RecipeVideoCompressor {
  RecipeVideoCompressor({
    Future<Directory> Function()? tempDirectory,
    this.timeout = VideoCompressionPolicy.timeout,
    this.requiredTimeout = VideoCompressionPolicy.requiredTimeout,
  }) : _tempDirectory = tempDirectory ?? getTemporaryDirectory;

  final Future<Directory> Function() _tempDirectory;
  final Duration timeout;
  final Duration requiredTimeout;
  final _plugin = VVideoCompressor();
  Directory? _workDir;

  /// Path of the compressed MP4, or null when the original should be uploaded:
  /// not worthwhile, failed, timed out, not smaller, or cancelled. Never throws.
  /// [onStart] fires only if compression actually runs.
  Future<String?> compress(
    String path, {
    required CancelToken cancelToken,
    void Function()? onStart,
    void Function(double progress)? onProgress,
  }) async {
    try {
      final bytes = await File(path).length();
      if (bytes <= VideoCompressionPolicy.minBytes) return null;
      final info = await _plugin.getVideoInfo(path).timeout(const Duration(seconds: 10));
      if (info == null || cancelToken.isCancelled) return null;
      final duration = Duration(milliseconds: info.durationMillis);
      if (!VideoCompressionPolicy.isWorthwhile(bytes: bytes, duration: duration)) return null;

      final workDir = _workDir = await (await _tempDirectory()).createTemp('recipe_video_');
      if (cancelToken.isCancelled) return await _discard();
      onStart?.call();

      var active = true;
      final encoding = _plugin.compressVideo(
        path,
        VVideoCompressionConfig.medium(
          outputPath: workDir.path,
          advanced: const VVideoAdvancedConfig(
            videoCodec: VVideoCodec.h264,
            videoBitrate: VideoCompressionPolicy.videoBitrate,
            audioBitrate: VideoCompressionPolicy.audioBitrate,
            frameRate: VideoCompressionPolicy.frameRate,
          ),
        ),
        onProgress: (p) {
          if (active) onProgress?.call(p.clamp(0.0, 1.0));
        },
      );
      // On Android the plugin's future never completes once cancelled, so it
      // has to be raced rather than awaited.
      final result = await Future.any<VVideoCompressionResult?>([
        encoding,
        cancelToken.whenCancel.then((_) => null),
        Future.delayed(
          VideoCompressionPolicy.isRequired(bytes: bytes, duration: duration) ? requiredTimeout : timeout,
          () => null,
        ),
      ]);
      active = false;
      if (result == null) {
        await _plugin.cancelCompression();
        return await _discard();
      }
      // The plugin may drop to 360p/240p when the encoder struggles; text in
      // the video would no longer be readable.
      final readable =
          result.quality == VVideoCompressQuality.medium || result.quality == VVideoCompressQuality.low;
      final output = File(result.compressedFilePath);
      final size = await output.length();
      if (!readable || size == 0 || size >= bytes) return await _discard();
      return output.path;
    } catch (_) {
      // Compression is an optimisation; the original is still uploadable.
      return await _discard();
    }
  }

  Future<String?> _discard() async {
    await dispose();
    return null;
  }

  Future<void> dispose() async {
    final dir = _workDir;
    _workDir = null;
    try {
      await dir?.delete(recursive: true);
    } on FileSystemException {
      // Lives in the cache directory, so the OS reclaims it eventually.
    }
  }
}
