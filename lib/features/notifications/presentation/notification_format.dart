import '../domain/entities/notification.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// "Vừa xong" / "5 phút trước" / "3 giờ trước" / "2 ngày trước", then the
/// date (dd/MM/yyyy) once it is a week old.
String notificationRelativeTime(DateTime createdAt, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(createdAt);
  if (diff.inMinutes < 1) return 'Vừa xong';
  if (diff.inHours < 1) return '${diff.inMinutes} phút trước';
  if (diff.inDays < 1) return '${diff.inHours} giờ trước';
  if (diff.inDays < 7) return '${diff.inDays} ngày trước';
  return '${_two(createdAt.day)}/${_two(createdAt.month)}/${createdAt.year}';
}

const _weekdays = ['Thứ Hai', 'Thứ Ba', 'Thứ Tư', 'Thứ Năm', 'Thứ Sáu', 'Thứ Bảy', 'Chủ Nhật'];

/// Section heading: "Hôm nay" / "Hôm qua" / "Thứ Hai, 01/12/2026".
String notificationDayLabel(DateTime createdAt, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final day = DateTime(createdAt.year, createdAt.month, createdAt.day);
  final todayStart = DateTime(today.year, today.month, today.day);
  if (day == todayStart) return 'Hôm nay';
  if (day == todayStart.subtract(const Duration(days: 1))) return 'Hôm qua';
  return '${_weekdays[createdAt.weekday - 1]}, ${_two(createdAt.day)}/${_two(createdAt.month)}/${createdAt.year}';
}

/// Short label of what a notification is about, shown as a chip on each row.
String notificationTypeLabel(NotificationRefType type) {
  switch (type) {
    case NotificationRefType.order:
      return 'Đơn hàng';
    case NotificationRefType.comment:
      return 'Bình luận';
    case NotificationRefType.rating:
      return 'Đánh giá';
    case NotificationRefType.requestQuote:
      return 'Đặt sỉ';
    case NotificationRefType.product:
      return 'Khác';
  }
}

/// Same rules as `openNotificationTarget`, without the lookup: whether a tap
/// opens a page (to show a chevron).
bool notificationHasTarget(AppNotification notification) {
  switch (notification.refType) {
    case NotificationRefType.requestQuote:
      return true; // Without an id it still opens the request-quote list.
    case NotificationRefType.order:
    case NotificationRefType.comment:
    case NotificationRefType.rating:
      return notification.refId?.isNotEmpty ?? false;
    case NotificationRefType.product:
      return false;
  }
}
