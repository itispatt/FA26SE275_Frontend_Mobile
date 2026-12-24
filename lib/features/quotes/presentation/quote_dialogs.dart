import 'package:flutter/material.dart';

import '../../../shared/widgets/confirm_dialog.dart';

/// Asked before the customer cancels a wholesale request, from the list and from its detail screen.
Future<bool> confirmCancelQuote(BuildContext context) => showConfirmDialog(
  context,
  title: 'Hủy yêu cầu đặt sỉ',
  message: 'Bạn có chắc muốn hủy yêu cầu này?',
  confirmLabel: 'Hủy yêu cầu',
  cancelLabel: 'Không',
  destructive: true,
);
