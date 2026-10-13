import 'package:flutter/material.dart';
import '../../../../core/theme/app_spacing.dart';

/// Shared chrome for the guest auth flow (login/register/verify/forgot),
/// mirroring the centered card layout of `src/pages/auth/*.tsx` on web.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Title + optional description shown at the top of an auth screen.
class AuthHeader extends StatelessWidget {
  const AuthHeader({super.key, required this.title, this.description, this.centered = false});

  final String title;
  final String? description;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final align = centered ? TextAlign.center : TextAlign.start;
    final crossAxis = centered ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    return Column(
      crossAxisAlignment: crossAxis,
      children: [
        Text(title, style: theme.headlineSmall, textAlign: align),
        if (description != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(description!, style: theme.bodySmall, textAlign: align),
        ],
      ],
    );
  }
}
