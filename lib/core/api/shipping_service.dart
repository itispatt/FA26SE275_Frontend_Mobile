import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/orders/domain/entities/shipping_option.dart';

AddressOption _optionFromJson(Map<String, dynamic> json) {
  return AddressOption(code: json['code'] as String, name: json['name'] as String);
}

/// Address-picker lookups and shipping-rate quotes for checkout
/// (`/api/v1/shipping/*` — see `API_REFERENCE.md` section 35). Customer-role
/// only on mobile, matching the controller's
/// `hasAnyRole('CUSTOMER','MANAGER','STAFF')`.
class ShippingService {
  ShippingService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  Future<List<AddressOption>> getCities() async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.shippingCities);
    final list = res.data!['data'] as List;
    return list.map((e) => _optionFromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<AddressOption>> getDistricts(String cityCode) async {
    final res = await _dio.get<Map<String, dynamic>>('${ApiConstants.shippingCities}/$cityCode/districts');
    final list = res.data!['data'] as List;
    return list.map((e) => _optionFromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<AddressOption>> getWards(String districtCode) async {
    final res = await _dio.get<Map<String, dynamic>>('/api/v1/shipping/districts/$districtCode/wards');
    final list = res.data!['data'] as List;
    return list.map((e) => _optionFromJson(e as Map<String, dynamic>)).toList();
  }

  /// [items] is `{productUnitId, quantity}` pairs, mirroring
  /// `ShippingRatesRequest.items` (`OrderItemRequest[]`).
  Future<List<ShippingRate>> getRates({
    required String paymentMethod,
    required String provinceCode,
    required String districtCode,
    required String wardCode,
    required List<Map<String, dynamic>> items,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      ApiConstants.shippingRates,
      data: {
        'paymentMethod': paymentMethod,
        'provinceCode': provinceCode,
        'districtCode': districtCode,
        'wardCode': wardCode,
        'items': items,
      },
    );
    final list = res.data!['data'] as List;
    return list
        .map(
          (e) => ShippingRate(
            id: (e as Map<String, dynamic>)['id'] as String,
            carrierName: e['carrierName'] as String,
            carrierLogo: e['carrierLogo'] as String?,
            service: e['service'] as String,
            expected: e['expected'] as String?,
            codFee: (e['codFee'] as num?)?.toDouble() ?? 0,
            totalFee: (e['totalFee'] as num?)?.toDouble() ?? 0,
            shippingFee: (e['shippingFee'] as num?)?.toDouble() ?? 0,
          ),
        )
        .toList();
  }
}
