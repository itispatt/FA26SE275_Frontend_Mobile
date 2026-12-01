import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/orders/data/models/create_order_dto.dart';
import '../../features/vouchers/data/models/voucher_model.dart';
import '../../features/vouchers/domain/entities/voucher.dart';

/// Customer voucher lookups, backed by the real `CustomerVoucherController`
/// (`/api/v1/vouchers`). Errors are left as the raw [DioException] so callers
/// can read the backend's `code` (`VOUCHER_EXPIRED`, …) via
/// `apiErrorMessage` instead of this layer flattening them into strings.
class VoucherService {
  VoucherService({Dio? dio}) : _dio = dio ?? DioClient.instance.dio;

  final Dio _dio;

  /// `GET /vouchers/available` — active vouchers still in their window and in
  /// stock, soonest-to-expire first (the backend's fixed sort). It does not
  /// know whether *this* customer has used up their per-customer limit, so a
  /// listed voucher can still fail [validate] with
  /// `VOUCHER_USAGE_LIMIT_REACHED`.
  Future<VoucherPage> getAvailable({int page = 0, int size = 20}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      ApiConstants.vouchersAvailable,
      queryParameters: {'page': page, 'size': size},
    );
    final body = res.data!['data'] as Map<String, dynamic>;
    final data = (body['content'] as List? ?? const [])
        .map((e) => VoucherModel.fromJson(e as Map<String, dynamic>))
        .toList();
    final totalPages = (body['totalPages'] as num?)?.toInt() ?? 1;
    final number = (body['number'] as num?)?.toInt() ?? page;
    final totalElements = (body['totalElements'] as num?)?.toInt() ?? data.length;
    return VoucherPage(data: data, hasNextPage: number + 1 < totalPages, totalCount: totalElements);
  }

  /// `POST /vouchers/validate` — checks [code] against [items] and returns the
  /// estimated discount. The backend's `voucherCode` is `@NotBlank`, so a
  /// blank [code] is rejected here without a request rather than turning
  /// into a code-less 400.
  Future<VoucherPreview> validate({required String code, required List<CreateOrderItemDTO> items}) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(code, 'code', 'Voucher code must not be blank');
    final res = await _dio.post<Map<String, dynamic>>(
      ApiConstants.vouchersValidate,
      data: {'voucherCode': trimmed, 'items': items.map((e) => e.toJson()).toList()},
    );
    return VoucherModel.previewFromJson(res.data!['data'] as Map<String, dynamic>);
  }
}
