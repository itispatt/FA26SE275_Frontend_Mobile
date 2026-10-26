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
      content: 'Đơn hàng ORD-1001 đang được giao!',
      createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      refType: NotificationRefType.order,
      refId: 'ORD-1001',
    ),
    NotificationModel(
      id: 'n2',
      content: 'Công thức "Classic Sourdough Loaf" vừa được cập nhật.',
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
      refType: NotificationRefType.recipe,
      refId: 'r1',
    ),
    NotificationModel(
      id: 'n3',
      content: 'Yêu cầu báo giá của bạn đã được phản hồi.',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
      refType: NotificationRefType.system,
      isRead: true,
    ),
    NotificationModel(
      id: 'n4',
      content: 'Kiện hàng GOSHIP2026092012001 đã được giao thành công.',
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
      throw Exception('Không thể tải thông báo: $e');
    }
  }

  Future<AppNotification> markRead(String id) async {
    try {
      // TODO: replace with `await _dio.patch('${ApiConstants.notifications}/$id', data: const UpdateNotificationDTO(isRead: true).toJson());`
      final index = _notifications.indexWhere((n) => n.id == id);
      if (index == -1) throw Exception('Không tìm thấy thông báo $id');
      final updated = _notifications[index].copyWith(isRead: true);
      _notifications[index] = updated;
      return updated.toEntity();
    } catch (e) {
      throw Exception('Không thể cập nhật thông báo: $e');
    }
  }
}
