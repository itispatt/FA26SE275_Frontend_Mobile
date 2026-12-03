import 'package:flutter/material.dart';

/// "Throw this away?" prompt. True only when the user chose to discard.
Future<bool> confirmDiscard(BuildContext context, {required String title, required String message}) async {
  final discard = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Ở lại')),
        TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Bỏ')),
      ],
    ),
  );
  return discard ?? false;
}
