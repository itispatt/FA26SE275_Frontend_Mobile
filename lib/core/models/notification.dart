enum NotificationRefType { order, shipment, recipe, system }

NotificationRefType _refTypeFromJson(String? value) {
  return NotificationRefType.values.firstWhere((t) => t.name == value, orElse: () => NotificationRefType.system);
}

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

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      refType: _refTypeFromJson(json['refType'] as String?),
      refId: json['refId'] as String?,
      isRead: json['isRead'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'refType': refType.name,
        'refId': refId,
        'isRead': isRead,
      };
}
