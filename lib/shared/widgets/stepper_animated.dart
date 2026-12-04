import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';

/// One step of [StepperAnimated].
class StepData {
  const StepData({required this.title, required this.icon, this.description = ''});

  final String title;
  final IconData icon;

  /// Shown under the stepper while this step is the current one.
  final String description;
}

enum StepStatus { pending, active, completed }

/// Horizontal status stepper driven only from outside: change [activeIndex]
/// (e.g. after reloading from the backend) and it animates there. Not tappable.
///
/// While the current step is active and there is a next one to reach, the
/// progress bar and its marker breathe forward toward that next step and
/// back, on a loop, to hint "waiting on the next step". The moment
/// [activeIndex] actually advances, the loop stops and the bar settles at
/// the new position for good — it never breathes backward again.
///
/// `-1` means nothing has started; `steps.length` means everything is done.
/// With "reduce motion" on, changes are instant and nothing pulses.
class StepperAnimated extends StatefulWidget {
  const StepperAnimated({super.key, required this.steps, required this.activeIndex})
    : assert(steps.length > 1),
      assert(activeIndex >= -1 && activeIndex <= steps.length);

  final List<StepData> steps;
  final int activeIndex;

  @override
  State<StepperAnimated> createState() => _StepperAnimatedState();
}

class _StepperAnimatedState extends State<StepperAnimated> with TickerProviderStateMixin {
  static const _circle = 32.0;
  static const _pulseScale = 1.45;
  static const _marker = 12.0;
  static const _track = 4.0;
  static const _milestone = 8.0;

  /// Time to move to a new step, and for one reach toward the next one.
  static const _advanceMs = 900;
  static const _breatheMs = 1800;

  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  late final Animation<double> _pulseCurve = CurvedAnimation(parent: _pulse, curve: Curves.easeInOut);
  late final Animation<double> _ringScale = Tween(begin: 1.0, end: _pulseScale).animate(_pulseCurve);
  late final Animation<double> _ringOpacity = Tween(begin: 1.0, end: 0.2).animate(_pulseCurve);

  /// Drives the "breathing toward the next step" loop on the progress track.
  late final AnimationController _progressPulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _breatheMs),
  );
  late final Animation<double> _progressPulseCurve = CurvedAnimation(parent: _progressPulse, curve: Curves.easeInOut);

  bool _reduceMotion = false;

  bool get _hasActiveStep => widget.activeIndex >= 0 && widget.activeIndex < widget.steps.length;

  /// True while there is a next step worth reaching toward.
  bool get _shouldPulseProgress =>
      !_reduceMotion && _hasActiveStep && widget.activeIndex < widget.steps.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncPulse();
    _syncProgressPulse();
  }

  @override
  void didUpdateWidget(StepperAnimated oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
    _syncProgressPulse();
  }

  /// Runs the endless ring pulse only while there is a step to pulse around.
  void _syncPulse() {
    if (_reduceMotion || !_hasActiveStep) {
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  /// Runs the endless "reach for the next step" loop only while one applies;
  /// once the step actually advances (or we're at the last step / not
  /// started / all done), it stops and the bar just holds its settled value.
  void _syncProgressPulse() {
    if (!_shouldPulseProgress) {
      _progressPulse
        ..stop()
        ..value = 0;
    } else if (!_progressPulse.isAnimating) {
      _progressPulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _progressPulse.dispose();
    super.dispose();
  }

  Duration _duration(int milliseconds) => _reduceMotion ? Duration.zero : Duration(milliseconds: milliseconds);

  StepStatus _statusOf(int index) => index < widget.activeIndex
      ? StepStatus.completed
      : index == widget.activeIndex
      ? StepStatus.active
      : StepStatus.pending;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final count = widget.steps.length;
    final current = widget.activeIndex.clamp(0, count - 1);
    final description = _hasActiveStep ? widget.steps[current].description : '';
    final stateLabel = widget.activeIndex < 0
        ? 'Chưa bắt đầu'
        : _hasActiveStep
        ? 'Bước ${current + 1} trên $count: ${widget.steps[current].title}'
        : 'Đã hoàn tất';

    return Semantics(
      container: true,
      liveRegion: true,
      label: description.isEmpty ? stateLabel : '$stateLabel. $description',
      child: ExcludeSemantics(
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, constraints) => _buildTrack(constraints.maxWidth / count, current),
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var i = 0; i < count; i++) Expanded(child: _buildStep(theme, i))],
            ),
            if (widget.steps.any((s) => s.description.isNotEmpty)) ...[
              const SizedBox(height: AppSpacing.sm),
              _buildDescription(theme, description),
            ],
          ],
        ),
      ),
    );
  }

  /// Faded track from the first step's centre to the last one, the filled part
  /// up to the current step, and the marker sliding along it. While waiting
  /// on the current step, both breathe forward toward the next one and back.
  Widget _buildTrack(double slot, int current) {
    final start = slot / 2;
    final length = slot * (widget.steps.length - 1);
    final progress = current / (widget.steps.length - 1);
    final nextProgress = (current + 1).clamp(0, widget.steps.length - 1) / (widget.steps.length - 1);
    final pulse = _shouldPulseProgress;
    final bar = BorderRadius.circular(_track);

    return SizedBox(
      height: _marker + 4,
      child: Stack(
        children: [
          Positioned(
            left: start,
            width: length,
            top: (_marker + 4 - _track) / 2,
            height: _track,
            child: DecoratedBox(
              decoration: BoxDecoration(color: AppColors.surfaceContainerHighest, borderRadius: bar),
            ),
          ),
          Positioned(
            left: start,
            top: (_marker + 4 - _track) / 2,
            height: _track,
            child: _animatedTrackValue(
              target: progress,
              next: nextProgress,
              pulse: pulse,
              curve: Curves.easeOutCubic,
              builder: (value) => SizedBox(
                width: length * value,
                child: DecoratedBox(decoration: BoxDecoration(color: AppColors.primary, borderRadius: bar)),
              ),
            ),
          ),
          // One small circle per step: filled once the order has reached it.
          for (var i = 0; i < widget.steps.length; i++)
            Positioned(
              left: slot * i + slot / 2 - _milestone / 2,
              top: (_marker + 4 - _milestone) / 2,
              child: AnimatedContainer(
                key: ValueKey('stepper-milestone-$i'),
                duration: _duration(_advanceMs),
                width: _milestone,
                height: _milestone,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= widget.activeIndex ? AppColors.primary : AppColors.background,
                  border: Border.all(
                    color: i <= widget.activeIndex ? AppColors.primary : AppColors.mutedForeground,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          _animatedTrackValue(
            target: progress,
            next: nextProgress,
            pulse: pulse,
            curve: Curves.easeOutBack,
            builder: (value) => Positioned(
              left: start + length * value - _marker / 2,
              top: 2,
              child: AnimatedOpacity(
                duration: _duration(200),
                opacity: _hasActiveStep ? 1 : 0,
                child: Container(
                  key: const ValueKey('stepper-marker'),
                  width: _marker,
                  height: _marker,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.background, width: 2),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A 0-1 "how far along the track" value that eases to [target] whenever it
  /// changes, and — only while [pulse] is true — keeps breathing on from
  /// there toward [next] and back, forever, until [target] itself moves (at
  /// which point it eases to the new [target] and, if still applicable,
  /// resumes breathing toward the next milestone after that).
  Widget _animatedTrackValue({
    required double target,
    required double next,
    required bool pulse,
    required Curve curve,
    required Widget Function(double value) builder,
  }) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: target),
      duration: _duration(_advanceMs),
      curve: curve,
      builder: (context, settled, _) {
        if (!pulse) return builder(settled);
        return AnimatedBuilder(
          animation: _progressPulseCurve,
          builder: (context, _) => builder(settled + (next - settled) * _progressPulseCurve.value),
        );
      },
    );
  }

  Widget _buildStep(TextTheme theme, int index) {
    final step = widget.steps[index];
    final status = _statusOf(index);
    final active = status == StepStatus.active;
    final (fill, border, foreground) = switch (status) {
      StepStatus.pending => (AppColors.background, AppColors.border, AppColors.mutedForeground),
      StepStatus.active => (AppColors.primaryContainer, AppColors.primary, AppColors.onPrimaryContainer),
      StepStatus.completed => (AppColors.primary, AppColors.primary, AppColors.primaryForeground),
    };
    return Column(
      children: [
        SizedBox(
          height: _circle * _pulseScale,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (active && !_reduceMotion)
                FadeTransition(
                  opacity: _ringOpacity,
                  child: ScaleTransition(
                    scale: _ringScale,
                    child: Container(
                      key: const ValueKey('stepper-pulse'),
                      width: _circle,
                      height: _circle,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 2),
                      ),
                    ),
                  ),
                ),
              AnimatedContainer(
                duration: _duration(300),
                width: _circle,
                height: _circle,
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(color: border, width: 2),
                ),
                child: AnimatedScale(
                  scale: active ? 1.1 : 1,
                  duration: _duration(300),
                  child: _buildIcon(step, status, foreground),
                ),
              ),
            ],
          ),
        ),
        Text(
          step.title,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.bodySmall?.copyWith(
            color: status == StepStatus.pending ? AppColors.mutedForeground : AppColors.foreground,
            fontWeight: active ? FontWeight.w700 : null,
          ),
        ),
      ],
    );
  }

  /// Step icon <-> check mark, popping in with a quarter turn.
  Widget _buildIcon(StepData step, StepStatus status, Color color) {
    final done = status == StepStatus.completed;
    return AnimatedSwitcher(
      duration: _duration(250),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: animation,
        child: RotationTransition(
          turns: Tween(begin: child.key == const ValueKey(true) ? -0.25 : 0.25, end: 0.0).animate(animation),
          child: child,
        ),
      ),
      child: Icon(done ? Icons.check : step.icon, key: ValueKey(done), size: 16, color: color),
    );
  }

  /// The old text leaves upwards while the new one rises from below.
  Widget _buildDescription(TextTheme theme, String description) {
    const shift = 8.0;
    final incoming = ValueKey(description);
    return ClipRect(
      child: AnimatedSwitcher(
        duration: _duration(200),
        transitionBuilder: (child, animation) {
          final from = child.key == incoming ? shift : -shift;
          return FadeTransition(
            opacity: animation,
            child: AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, from * (1 - animation.value)),
                child: child,
              ),
            ),
          );
        },
        child: SizedBox(
          key: incoming,
          width: double.infinity,
          child: Text(description, textAlign: TextAlign.center, style: theme.bodySmall),
        ),
      ),
    );
  }
}