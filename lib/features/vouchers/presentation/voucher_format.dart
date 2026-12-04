import '../../../core/utils/currency_utils.dart';
import '../domain/entities/voucher.dart';

/// Voucher amounts in the app's single price format ([formatVnd], e.g.
/// `50.000đ`) so they read the same as cart, checkout and order prices.
String formatDong(double value) => formatVnd(value);

String _number(double value) => value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();

/// "Giảm 10% (tối đa 50.000đ)" for a percentage voucher, "Giảm 30.000đ" for a
/// fixed amount. A percentage voucher without a cap just says "Giảm 10%".
String voucherBenefitText(Voucher voucher) {
  switch (voucher.discountType) {
    case DiscountType.percent:
      final cap = voucher.maxDiscountAmount;
      final percent = 'Giảm ${_number(voucher.discountValue)}%';
      return cap == null ? percent : '$percent (tối đa ${formatDong(cap)})';
    case DiscountType.fixedAmount:
      return 'Giảm ${formatDong(voucher.discountValue)}';
  }
}

/// Null when the voucher has no minimum order.
String? voucherMinOrderText(Voucher voucher) =>
    voucher.minOrderValue > 0 ? 'Đơn tối thiểu ${formatDong(voucher.minOrderValue)}' : null;

/// "HSD: 31/12/2026", or null when the voucher has no end date.
String? voucherExpiryText(Voucher voucher) {
  final end = voucher.endDate;
  if (end == null) return null;
  final day = end.day.toString().padLeft(2, '0');
  final month = end.month.toString().padLeft(2, '0');
  return 'HSD: $day/$month/${end.year}';
}

/// "Còn 7 lượt", or null when the backend gave no remaining quantity.
String? voucherRemainingText(Voucher voucher) {
  final remaining = voucher.remainingQuantity;
  return remaining == null ? null : 'Còn $remaining lượt';
}
