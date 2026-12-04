import '../../domain/entities/notification.dart';

NotificationRefType _refTypeFromJson(String? value) {
  switch (value) {
    case 'ORDER':
      return NotificationRefType.order;
    case 'COMMENT':
      return NotificationRefType.comment;
    case 'RATING':
      return NotificationRefType.rating;
    case 'REQUEST_QUOTE':
      return NotificationRefType.requestQuote;
    default:
      // `PRODUCT` (and any future value) — the UI treats this as
      // non-navigable, same as an unrecognized type.
      return NotificationRefType.product;
  }
}

class NotificationModel {
  const NotificationModel({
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

  NotificationModel copyWith({bool? isRead}) => NotificationModel(
    id: id,
    title: title,
    content: content,
    createdAt: createdAt,
    refType: refType,
    refId: refId,
    isRead: isRead ?? this.isRead,
  );

  /// Backend's `NotificationResponse` field is `read`, not `isRead`.
  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      // Defensive: WebSocket payloads used to carry `createdAt: null` when
      // pushed before the INSERT was flushed (BE_REQUESTS.md item 9, fixed
      // BE-side by sending after commit).
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      refType: _refTypeFromJson(json['refType'] as String?),
      refId: json['refId'] as String?,
      isRead: json['read'] as bool? ?? false,
    );
  }

  AppNotification toEntity() {
    return AppNotification(
      id: id,
      title: title,
      content: content,
      createdAt: createdAt,
      refType: refType,
      refId: refId,
      isRead: isRead,
    );
  }
}
