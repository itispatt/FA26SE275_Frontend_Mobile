enum NotificationRefType { order, shipment, recipe, system }

class AppNotification {
  const AppNotification({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.refType,
    this.refId,
    this.isRead = false,
  });

  final String id;
  final String content;
  final DateTime createdAt;
  final NotificationRefType refType;
  final String? refId;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    content: content,
    createdAt: createdAt,
    refType: refType,
    refId: refId,
    isRead: isRead ?? this.isRead,
  );
}
