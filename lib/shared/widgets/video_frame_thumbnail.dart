import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../core/theme/app_colors.dart';

/// Shows a still frame of [videoUrl] as a cover image — for recipes that
/// have a video but no image (e.g. ones AI video extraction created), which
/// would otherwise show a blank placeholder.
///
/// Opens a muted, paused player and seeks a little past the start (the very
/// first frame of a cooking video is often black). Each instance holds a
/// decoder while on screen, so this is only meant as a fallback when no
/// real image exists; list views build cards lazily, which bounds how many
/// are alive at once.
class VideoFrameThumbnail extends StatefulWidget {
  const VideoFrameThumbnail({super.key, required this.videoUrl, this.placeholder});

  final String videoUrl;

  /// Shown while loading and if the video can't be opened.
  final Widget? placeholder;

  @override
  State<VideoFrameThumbnail> createState() => _VideoFrameThumbnailState();
}

class _VideoFrameThumbnailState extends State<VideoFrameThumbnail> {
  VideoPlayerController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(VideoFrameThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _controller?.dispose();
      _controller = null;
      _ready = false;
      _open();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.videoUrl),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setVolume(0);
      final duration = controller.value.duration;
      final target = duration > const Duration(seconds: 4) ? const Duration(seconds: 1) : Duration.zero;
      await controller.seekTo(target);
      if (!mounted || _controller != controller) return;
      setState(() => _ready = true);
    } catch (_) {
      // Keep the placeholder.
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final placeholder = widget.placeholder ?? Container(color: AppColors.muted);
    if (!_ready || controller == null || !controller.value.isInitialized) return placeholder;
    final size = controller.value.size;
    if (size.isEmpty) return placeholder;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: size.width, height: size.height, child: VideoPlayer(controller)),
      ),
    );
  }
}
