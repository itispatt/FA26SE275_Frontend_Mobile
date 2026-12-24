import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The one "are you sure?" dialog. True only when the user pressed [confirmLabel]; dismissing it or
/// pressing [cancelLabel] gives false.
///
/// Set [destructive] for anything that can't be undone (delete, cancel an order or a request, throw
/// away input): the confirm button turns red, so the user can tell those apart at a glance.
/// Mirrors the web's `ConfirmationDialog`.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Hủy',
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(cancelLabel)),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: destructive ? TextButton.styleFrom(foregroundColor: AppColors.destructive) : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
