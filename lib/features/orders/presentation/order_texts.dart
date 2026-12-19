import '../domain/entities/order.dart';
import '../domain/entities/order_history.dart';

/// What to warn about before cancelling [order], or null when a plain cancel
/// needs no confirmation (nothing is held back and nothing was paid).
///
/// The backend refunds the voucher on every cancel and restocks the goods;
/// money paid through PayOS is not refunded automatically: the customer sends
/// a refund request from the cancelled order (`OrderSupportSection`).
String? cancelConfirmationMessage(Order order) {
  final lines = <String>[];
  if (order.hasVoucher) lines.add('Mã giảm giá ${order.voucherCode} sẽ được hoàn lại cho bạn.');
  if (order.isPaidOnline) {
    lines.add(
      'Đơn hàng đã thanh toán qua PayOS. Tiền không hoàn tự động: sau khi hủy, '
      'hãy gửi yêu cầu hoàn tiền ở mục "Hỗ trợ" trong đơn hàng này.',
    );
  }
  if (lines.isEmpty) return null;
  return ['Bạn có chắc muốn hủy đơn hàng ${order.code}?', ...lines].join('\n\n');
}

/// Snackbar shown once cancelling succeeded. [wasPaid] is `isPaidOnline` from
/// before: the cancel button sits at the bottom of the screen while the refund
/// button appears at the top, so it says where to look.
String cancelSuccessMessage(Order cancelled, {bool wasPaid = false}) => [
  'Đã hủy đơn hàng.',
  if (cancelled.hasVoucher) 'Mã giảm giá ${cancelled.voucherCode} đã được hoàn lại.',
  if (wasPaid) 'Gửi yêu cầu hoàn tiền ở đầu trang này.',
].join(' ');

/// Headline of one order-history entry, written for the customer.
String orderHistoryTitle(OrderHistoryEntry entry) {
  switch (entry.action) {
    case OrderHistoryAction.created:
      // The backend's note on a replacement order names the original one.
      if (entry.note?.startsWith('Đơn giao bù') ?? false) return 'Cửa hàng tạo đơn giao bù';
      return entry.toStatus == OrderStatus.awaitingPayment ? 'Đặt hàng, chờ thanh toán' : 'Đặt hàng thành công';
    case OrderHistoryAction.statusChanged:
      switch (entry.toStatus) {
        case OrderStatus.pending:
          return entry.fromStatus == OrderStatus.awaitingPayment
              ? 'Đã thanh toán, chờ cửa hàng xác nhận'
              : 'Chờ cửa hàng xác nhận';
        case OrderStatus.confirmed:
          return 'Cửa hàng đã xác nhận đơn';
        case OrderStatus.readyToShip:
          return 'Đã đóng gói, chờ giao cho đơn vị vận chuyển';
        case OrderStatus.shipping:
          return 'Đang giao hàng';
        case OrderStatus.delivered:
          return 'Giao hàng thành công';
        case OrderStatus.returned:
          return 'Đơn hàng đã được hoàn về cửa hàng';
        case OrderStatus.awaitingPayment:
        case OrderStatus.cancelled:
        case null:
          return 'Cập nhật trạng thái đơn hàng';
      }
    case OrderHistoryAction.cancelled:
      switch (entry.actor) {
        case OrderActor.customer:
          return 'Bạn đã hủy đơn hàng';
        case OrderActor.staff:
          return 'Cửa hàng đã hủy đơn hàng';
        case OrderActor.system:
          return 'Đơn hàng tự động bị hủy';
        case OrderActor.unknown:
          return 'Đơn hàng đã bị hủy';
      }
    // `toStatus` is deliberately ignored here (the backend records CONFIRMED
    // although the order stays DELIVERED).
    case OrderHistoryAction.receivedConfirmed:
      return 'Bạn đã xác nhận đã nhận hàng';
    case OrderHistoryAction.unknown:
      return 'Cập nhật đơn hàng';
  }
}

/// Backend notes that only restate the headline (or are internal), so they
/// are not shown under it.
const _redundantHistoryNotes = {'Đồng bộ từ đơn vị vận chuyển', 'Thanh toán PAYOS thành công'};

/// Secondary line under [orderHistoryTitle], or null when there is nothing
/// worth adding.
String? orderHistoryDetail(OrderHistoryEntry entry) {
  final note = entry.note?.trim();
  if (note == null || note.isEmpty || _redundantHistoryNotes.contains(note)) return null;
  if (entry.action == OrderHistoryAction.created && note == 'Nhân viên tạo đơn hộ khách') {
    return 'Nhân viên tạo đơn hộ bạn';
  }
  if (entry.action == OrderHistoryAction.cancelled) return 'Lý do: $note';
  return note;
}
