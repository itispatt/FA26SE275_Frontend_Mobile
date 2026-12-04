/// Mirrors the backend's `NotificationRefType` enum exactly (`notification/
/// enums/NotificationRefType.java`): a notification's `refId` points at an
/// order, a recipe comment, a recipe rating, a request-quote, or a product —
/// never at a shipment or "recipe" directly (comment/rating notifications
/// carry the comment/rating id, and the recipe id has to be resolved from
/// that via a lookup).
enum NotificationRefType { order, comment, rating, requestQuote, product }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.content,
    required this.createdAt,
    required this.refType,
    this.refId,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final NotificationRefType refType;
  final String? refId;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    title: title,
    content: content,
    createdAt: createdAt,
    refType: refType,
    refId: refId,
    isRead: isRead ?? this.isRead,
  );
}
