import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Sends system Back to [path] instead of closing the app.
class BackTo extends StatelessWidget {
  const BackTo({super.key, required this.path, required this.child});

  final String path;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(path);
      },
      child: child,
    );
  }
}
