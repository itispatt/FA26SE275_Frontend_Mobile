import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_badge.dart';
import '../domain/entities/quote_request.dart';

/// Icon, colour and badge variant per [QuoteStatus], shared by the request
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
        return AppColors.chart2;
      case QuoteStatus.ordered:
        return AppColors.success;
      case QuoteStatus.rejected:
        return AppColors.destructive;
      case QuoteStatus.cancelled:
        return AppColors.mutedForeground;
    }
  }

  AppBadgeVariant get badgeVariant {
    switch (this) {
      case QuoteStatus.ordered:
        return AppBadgeVariant.primary;
      case QuoteStatus.rejected:
      case QuoteStatus.cancelled:
        return AppBadgeVariant.outline;
      case QuoteStatus.pending:
      case QuoteStatus.inProgress:
        return AppBadgeVariant.secondary;
    }
  }
}

String formatQuoteDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String formatQuoteDateTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${formatQuoteDate(d)}';

/// Short display code for a request id (`Yêu cầu #1a2b3c4d`).
String quoteShortCode(String id) => id.length > 8 ? id.substring(0, 8) : id;
