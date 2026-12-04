import '../../domain/entities/notification.dart';

class NotificationsResponse {
  const NotificationsResponse({required this.data, required this.hasNextPage, required this.totalCount});

  final List<AppNotification> data;
  final bool hasNextPage;
  final int totalCount;
}
