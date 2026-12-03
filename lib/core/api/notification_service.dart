import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/notifications/domain/entities/notification.dart';
import '../../features/notifications/data/models/notification_model.dart';
import '../../features/notifications/data/models/notifications_response.dart';

/// Class-based service for notifications — backed by the real
/// `NotificationController` (`/api/v1/notifications`).
class NotificationService {
  NotificationService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  Future<NotificationsResponse> getAll({bool? read, int page = 0, int size = 50}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        ApiConstants.notifications,
        queryParameters: {if (read != null) 'read': read, 'page': page, 'size': size},
      );
      final page0 = res.data!['data'] as Map<String, dynamic>;
      final data = (page0['content'] as List? ?? const [])
          .map((e) => NotificationModel.fromJson(e as Map<String, dynamic>).toEntity())
          .toList();
      final totalPages = (page0['totalPages'] as num?)?.toInt() ?? 1;
      final number = (page0['number'] as num?)?.toInt() ?? 0;
      final totalElements = (page0['totalElements'] as num?)?.toInt() ?? data.length;
      return NotificationsResponse(data: data, hasNextPage: number + 1 < totalPages, totalCount: totalElements);
    } on DioException catch (e) {
      throw Exception('Không thể tải thông báo: ${e.message}');
    }
  }

  /// `GET /notifications/unread-count` → `{unreadCount}`.
  Future<int> getUnreadCount() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.notifications}/unread-count');
      return ((res.data!['data'] as Map<String, dynamic>)['unreadCount'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw Exception('Không thể tải số thông báo chưa đọc: ${e.message}');
    }
  }

  Future<AppNotification> markRead(String id) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>('${ApiConstants.notifications}/$id/read');
      return NotificationModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
    } on DioException catch (e) {
      throw Exception('Không thể cập nhật thông báo: ${e.message}');
    }
  }

  /// Returns how many notifications were marked read.
  Future<int> markAllRead() async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>('${ApiConstants.notifications}/read-all');
      return (res.data!['data'] as Map<String, dynamic>)['updatedCount'] as int? ?? 0;
    } on DioException catch (e) {
      throw Exception('Không thể đánh dấu tất cả đã đọc: ${e.message}');
    }
  }
}
