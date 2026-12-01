import 'dart:async';

import 'package:flutter/widgets.dart';
import '../../../../core/api/auth_exception.dart';
import '../../../../core/l10n/locale_controller.dart';

/// Locks an auth form's submit button after a 429 for the `Retry-After`
/// duration the backend sent, counting down once per second. A 429 without
/// the header (the per-email limit) only shows the message, no countdown.
mixin RateLimitCooldown<T extends StatefulWidget> on State<T> {
  DateTime? _blockedUntil;
  Timer? _cooldownTicker;

  Duration get cooldownRemaining {
    final until = _blockedUntil;
    if (until == null) return Duration.zero;
    final remaining = until.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool get isCoolingDown => cooldownRemaining > Duration.zero;

  /// Starts the countdown when [error] is a 429 carrying `Retry-After`.
  void startCooldownFrom(AuthException error) {
    final retryAfter = error.retryAfter;
    if (!error.isRateLimited || retryAfter == null) return;
    _blockedUntil = DateTime.now().add(retryAfter);
    _cooldownTicker?.cancel();
    _cooldownTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      if (!isCoolingDown) timer.cancel();
      setState(() {});
    });
  }

  /// Submit-button label: [label] normally, "Try again in Ns" while locked.
  String cooldownLabel(BuildContext context, String label) {
    if (!isCoolingDown) return label;
    final seconds = (cooldownRemaining.inMilliseconds / 1000).ceil();
    return context.tr('errors.retryIn', params: {'time': '${seconds}s'});
  }

  @override
  void dispose() {
    _cooldownTicker?.cancel();
    super.dispose();
  }
}
