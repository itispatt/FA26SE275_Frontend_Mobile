import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

/// Waiting screen while a photo is being recognised: a light bar sweeping over
/// the picture, a spinner and the time waited so far.
class ScanningView extends StatefulWidget {
  const ScanningView({super.key, required this.image});

  final File image;

  @override
  State<ScanningView> createState() => _ScanningViewState();
}

class _ScanningViewState extends State<ScanningView> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  Timer? _ticker;
  int _elapsedSeconds = 0;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _elapsedSeconds++));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // "Reduce motion": the bar rests in the middle instead of sweeping.
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep
        ..stop()
        ..value = 0.5;
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final muted = theme.bodySmall?.copyWith(color: AppColors.mutedForeground);
    final mm = (_elapsedSeconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_elapsedSeconds % 60).toString().padLeft(2, '0');
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        widget.image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.muted),
                      ),
                      ExcludeSemantics(child: _buildSweep()),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('AI đang phân tích nguyên liệu của bạn', style: muted, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox.square(dimension: 32, child: CircularProgressIndicator(strokeWidth: 3)),
            const SizedBox(height: AppSpacing.sm),
            Semantics(liveRegion: true, child: Text('Đang nhận diện…', style: theme.titleMedium)),
            Text('Đã chờ $mm:$ss', style: muted),
          ],
        ),
      ),
    );
  }

  /// The tinted area above the bar is the part already "read".
  Widget _buildSweep() {
    return LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: _sweep,
        builder: (context, _) {
          final y = Curves.easeInOut.transform(_sweep.value) * (constraints.maxHeight - 3);
          return Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: y,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.primaryContainer.withValues(alpha: 0.15),
                        AppColors.primaryContainer.withValues(alpha: 0.55),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: y,
                left: 0,
                right: 0,
                height: 3,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [BoxShadow(color: Colors.white, blurRadius: 12, spreadRadius: 1)],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
