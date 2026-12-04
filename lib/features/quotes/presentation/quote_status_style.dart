import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/status_tone_badge.dart';
import '../domain/entities/quote_request.dart';

/// Icon, colour and badge tone per [QuoteStatus], shared by the request
/// list and the request detail screen.
extension QuoteStatusStyle on QuoteStatus {
  IconData get icon {
    switch (this) {
      case QuoteStatus.pending:
        return Icons.hourglass_top_rounded;
      case QuoteStatus.inProgress:
        return Icons.autorenew_rounded;
      case QuoteStatus.ordered:
        return Icons.check_circle_outline;
      case QuoteStatus.rejected:
        return Icons.cancel_outlined;
      case QuoteStatus.cancelled:
        return Icons.block_rounded;
    }
  }

  Color get color {
    switch (this) {
      case QuoteStatus.pending:
        return AppColors.warning;
      case QuoteStatus.inProgress:
        return AppColors.primary;
      case QuoteStatus.ordered:
        return AppColors.success;
      case QuoteStatus.rejected:
        return AppColors.destructive;
      case QuoteStatus.cancelled:
        return AppColors.mutedForeground;
    }
  }

  /// The web's `STATUS_BADGE_CLASS` (`RequestQuotesPage.tsx`).
  StatusTone get tone => switch (this) {
    QuoteStatus.pending => StatusTone.warning,
    QuoteStatus.inProgress => StatusTone.info,
    QuoteStatus.ordered => StatusTone.success,
    QuoteStatus.rejected => StatusTone.danger,
    QuoteStatus.cancelled => StatusTone.neutral,
  };

  Widget get badge => StatusToneBadge(label: label, icon: icon, tone: tone);
}

String formatQuoteDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String formatQuoteDateTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${formatQuoteDate(d)}';

/// Short display code for a request id (`Yêu cầu #1a2b3c4d`).
String quoteShortCode(String id) => id.length > 8 ? id.substring(0, 8) : id;
