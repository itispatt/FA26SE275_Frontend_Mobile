import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:video_player/video_player.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';

/// Inline video player for a recipe's `videoUrl` — YouTube-style controls
/// (play/pause overlay, scrub bar, fullscreen) via Chewie, built lazily so
/// the network stream only opens once the user taps play.
class RecipeVideoPlayer extends StatefulWidget {
  const RecipeVideoPlayer({super.key, required this.videoUrl, this.thumbnailUrl});

  final String videoUrl;
  final String? thumbnailUrl;

  @override
  State<RecipeVideoPlayer> createState() => _RecipeVideoPlayerState();
}

class _RecipeVideoPlayerState extends State<RecipeVideoPlayer> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _isLoading = false;
  bool _hasError = false;

  @override
  void dispose() {
    _chewieController?.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      await controller.initialize();
      if (!mounted) {
        controller.dispose();
        return;
      }
      setState(() {
        _videoController = controller;
        _chewieController = ChewieController(
          videoPlayerController: controller,
          autoPlay: true,
          looping: false,
          aspectRatio: controller.value.aspectRatio == 0 ? 16 / 9 : controller.value.aspectRatio,
          materialProgressColors: ChewieProgressColors(
            playedColor: AppColors.primary,
            handleColor: AppColors.primary,
            bufferedColor: AppColors.muted,
            backgroundColor: Colors.white24,
          ),
          deviceOrientationsOnEnterFullScreen: const [
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ],
          deviceOrientationsAfterFullScreen: const [DeviceOrientation.portraitUp],
        );
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('RecipeVideoPlayer: failed to load ${widget.videoUrl}: $e');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: AspectRatio(
        aspectRatio: _chewieController?.aspectRatio ?? 16 / 9,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_chewieController != null) {
      return Chewie(controller: _chewieController!);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        if (widget.thumbnailUrl != null)
          Image.network(
            widget.thumbnailUrl!,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(color: AppColors.muted),
          )
        else
          Container(color: AppColors.muted),
        Container(color: Colors.black38),
        Center(
          child: _isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : IconButton(
                  iconSize: 56,
                  icon: Icon(_hasError ? Icons.error_outline : Icons.play_circle_fill, color: Colors.white),
                  onPressed: _start,
                ),
        ),
        if (_hasError)
          const Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Text(
              'Không thể tải video',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
