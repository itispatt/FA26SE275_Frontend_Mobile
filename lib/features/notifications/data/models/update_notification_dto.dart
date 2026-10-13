/// Request body for marking a notification's read state.
class UpdateNotificationDTO {
  const UpdateNotificationDTO({required this.isRead});

  final bool isRead;

  Map<String, dynamic> toJson() => {'isRead': isRead};
}
