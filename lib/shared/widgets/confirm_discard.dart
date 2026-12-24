import 'package:flutter/material.dart';

import 'confirm_dialog.dart';

/// "Throw this away?" prompt. True only when the user chose to discard.
Future<bool> confirmDiscard(BuildContext context, {required String title, required String message}) =>
    showConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: 'Bỏ',
      cancelLabel: 'Ở lại',
      destructive: true,
    );
