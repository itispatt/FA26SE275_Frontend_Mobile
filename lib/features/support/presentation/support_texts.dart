import 'package:flutter/material.dart';

import '../../../shared/widgets/status_tone_badge.dart';
import '../domain/entities/support_request.dart';

String supportRequestTitle(SupportRequest request) => switch (request.reason) {
  SupportRequestReason.cancelledPaid || SupportRequestReason.deliveryReturned => 'Yêu cầu hoàn tiền',
  SupportRequestReason.lateDelivery => 'Báo giao trễ',
  SupportRequestReason.missingItem => 'Báo thiếu hàng',
  SupportRequestReason.unknown => request.isRefund ? 'Yêu cầu hoàn tiền' : 'Yêu cầu hỗ trợ',
};

/// Same tones as wholesale quote requests (`QuoteStatusStyle.tone`).
StatusToneBadge supportRequestBadge(SupportRequest request) => switch (request.status) {
  SupportRequestStatus.pending => const StatusToneBadge(
    label: 'Chờ tiếp nhận',
    icon: Icons.hourglass_top_rounded,
    tone: StatusTone.warning,
  ),
  SupportRequestStatus.inProgress => const StatusToneBadge(
    label: 'Đang xử lý',
    icon: Icons.autorenew_rounded,
    tone: StatusTone.info,
  ),
  SupportRequestStatus.completed => StatusToneBadge(
    label: request.isRefund ? 'Đã hoàn tiền' : 'Đã xử lý',
    icon: Icons.check_circle_outline,
    tone: StatusTone.success,
  ),
  SupportRequestStatus.rejected => const StatusToneBadge(
    label: 'Bị từ chối',
    icon: Icons.cancel_outlined,
    tone: StatusTone.danger,
  ),
};

/// Only the last 4 digits: enough to recognise the account.
String maskAccountNumber(String number) =>
    number.length <= 4 ? number : '•••${number.substring(number.length - 4)}';

String formatSupportDateTime(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.hour)}:${two(d.minute)} ${two(d.day)}/${two(d.month)}/${d.year}';
}
