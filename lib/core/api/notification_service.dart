import 'package:dio/dio.dart';
import '../network/dio_client.dart';
import '../../features/notifications/domain/entities/notification.dart';
import '../../features/notifications/data/models/notification_model.dart';
import '../../features/notifications/data/models/notifications_response.dart';

/// Class-based service for notifications. Mock-backed until a real backend
/// exists — each method has a `// TODO` marking the real Dio call.
class NotificationService {
  NotificationService() : _dio = DioClient.instance.dio;

  // ignore: unused_field
  final Dio _dio;

  final List<NotificationModel> _notifications = [
    NotificationModel(
      id: 'n1',
      content: 'Order ORD-1001 is on its way!',
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      refType: NotificationRefType.order,
      refId: 'ORD-1001',
    ),
    NotificationModel(
      id: 'n2',
      content: 'Recipe "Classic Sourdough Loaf" was just updated.',
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
      refType: NotificationRefType.recipe,
      refId: 'r1',
    ),
    NotificationModel(
      id: 'n3',
      content: 'Your quote request has been responded to.',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      refType: NotificationRefType.system,
      isRead: true,
    ),
    NotificationModel(
      id: 'n4',
      content: 'Shipment GOSHIP2026092012001 was delivered.',
      createdAt: DateTime.now().subtract(const Duration(days: 6)),
      refType: NotificationRefType.shipment,
      refId: 'ORD-1000',
      isRead: true,
    ),
  ];

  Future<NotificationsResponse> getAll() async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.notifications);`
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final data = _notifications.map((m) => m.toEntity()).toList();
      return NotificationsResponse(data: data, hasNextPage: false, totalCount: data.length);
    } catch (e) {
      throw Exception('Failed to load notifications: $e');
    }
  }

  Future<AppNotification> markRead(String id) async {
    try {
      // TODO: replace with `await _dio.patch('${ApiConstants.notifications}/$id', data: const UpdateNotificationDTO(isRead: true).toJson());`
      final index = _notifications.indexWhere((n) => n.id == id);
      if (index == -1) throw Exception('Notification $id not found');
      final updated = _notifications[index].copyWith(isRead: true);
      _notifications[index] = updated;
      return updated.toEntity();
    } catch (e) {
      throw Exception('Failed to update notification: $e');
    }
  }
}
