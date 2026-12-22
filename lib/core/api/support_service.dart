import 'dart:io';

import 'package:dio/dio.dart';

import '../../features/support/data/models/support_request_model.dart';
import '../../features/support/domain/entities/support_request.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';

/// The customer side of refunds and complaints
/// (`CustomerSupportRequestController`). Failures are raw [DioException]s,
/// except [uploadEvidence]'s local checks; show them with `displayErrorMessage`.
class SupportService {
  SupportService({Dio? dio}) : _dio = dio ?? DioClient.instance.dio;

  final Dio _dio;

  /// BE `SupportFileServiceImpl`: JPG/PNG/WEBP, up to 5MB, one per request.
  static const maxImageBytes = 5 * 1024 * 1024;
  static const _imageTypes = {'jpg': 'jpeg', 'jpeg': 'jpeg', 'png': 'png', 'webp': 'webp'};

  /// Every request sent about the order, newest first.
  Future<List<SupportRequest>> getRequests(String orderId) async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.orderSupportRequests(orderId));
    return [
      for (final e in (res.data!['data'] as List? ?? const []).cast<Map<String, dynamic>>()) supportRequestFromJson(e),
    ];
  }

  /// True when the order is cancelled or returned, was paid, and has no other
  /// refund request than rejected ones.
  Future<bool> canRequestRefund(String orderId) async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.orderRefundEligibility(orderId));
    return res.data!['data'] as bool? ?? false;
  }

  /// The amount isn't sent: the backend always refunds the order's total.
  /// 409 `REFUND_ORDER_STATUS_INVALID`, `REFUND_ORDER_NOT_PAID` or `REFUND_ALREADY_REQUESTED` when the order stopped qualifying.
  Future<void> createRefund(
    String orderId, {
    required String bankName,
    required String accountNumber,
    required String accountHolder,
  }) async {
    await _dio.post<void>(
      ApiConstants.orderRefundRequests(orderId),
      data: {'bankName': bankName, 'accountNumber': accountNumber, 'accountHolder': accountHolder},
    );
  }

  /// 409 `COMPLAINT_*` for anything the order doesn't allow (any more).
  Future<void> reportLateDelivery(String orderId, {required String description}) async {
    await _dio.post<void>(
      ApiConstants.orderComplaints(orderId),
      data: {'reason': 'LATE_DELIVERY', 'description': description},
    );
  }

  /// [evidenceUrls] come from [uploadEvidence]. Same 409 as [reportLateDelivery].
  Future<void> reportMissingItems(
    String orderId, {
    required String description,
    required List<MissingItem> items,
    required List<String> evidenceUrls,
  }) async {
    await _dio.post<void>(
      ApiConstants.orderComplaints(orderId),
      data: {
        'reason': 'MISSING_ITEM',
        'description': description,
        'items': [
          for (final item in items) {'orderItemId': item.orderItemId, 'quantity': item.quantity},
        ],
        'evidenceUrls': evidenceUrls,
      },
    );
  }

  /// Uploads one photo and returns its URL. The content type is set from the
  /// extension because the backend rejects anything it can't recognise.
  Future<String> uploadEvidence(String path) async {
    final extension = path.contains('.') ? path.split('.').last.toLowerCase() : '';
    final subtype = _imageTypes[extension];
    if (subtype == null) throw Exception('Chỉ nhận ảnh JPG, PNG hoặc WEBP.');
    if (await File(path).length() > maxImageBytes) throw Exception('Ảnh quá lớn (tối đa 5MB).');
    final res = await _dio.post<Map<String, dynamic>>(
      ApiConstants.supportEvidences,
      data: FormData.fromMap({
        'file': await MultipartFile.fromFile(path, contentType: DioMediaType('image', subtype)),
      }),
      // A few MB over mobile data can outlast the 15s default.
      options: Options(sendTimeout: const Duration(minutes: 1), receiveTimeout: const Duration(seconds: 45)),
    );
    return res.data!['data'] as String;
  }
}
