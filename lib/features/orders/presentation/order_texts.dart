import '../domain/entities/order.dart';

/// What to warn about before cancelling [order], or null when a plain cancel
/// needs no confirmation (nothing is held back and nothing was paid).
///
/// The backend refunds the voucher on every cancel and restocks the goods;
/// money paid through PayOS is not refunded automatically, so that case says
/// so. The refund wording is provisional until the backend confirms the real
/// process (BE_REQUESTS_ORDER_VOUCHER.md, item 7).
String? cancelConfirmationMessage(Order order) {
  final lines = <String>[];
  if (order.hasVoucher) lines.add('Mã giảm giá ${order.voucherCode} sẽ được hoàn lại cho bạn.');
  if (order.isPaidOnline) {
    lines.add('Đơn hàng đã thanh toán qua PayOS. Tiền sẽ được hoàn lại theo quy trình của cửa hàng, không hoàn tự động.');
  }
  if (lines.isEmpty) return null;
  return ['Bạn có chắc muốn hủy đơn hàng ${order.code}?', ...lines].join('\n\n');
}

/// Snackbar shown once cancelling succeeded.
String cancelSuccessMessage(Order cancelled) =>
    cancelled.hasVoucher ? 'Đã hủy đơn hàng. Mã giảm giá ${cancelled.voucherCode} đã được hoàn lại.' : 'Đã hủy đơn hàng.';
