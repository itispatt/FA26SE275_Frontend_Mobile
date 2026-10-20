import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/profile/data/models/customer_address_dto.dart';
import '../../features/profile/data/models/customer_address_model.dart';
import '../../features/profile/domain/entities/customer_address.dart';

/// Saved delivery addresses — `/api/v1/customers/me/addresses` (see
/// `CustomerAddressController` on the backend). Customer-role only; a
/// customer may hold at most 5 addresses, exactly one marked default.
class CustomerAddressService {
  CustomerAddressService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  Future<List<CustomerAddress>> getAll() async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.customersMeAddresses);
    final list = res.data!['data'] as List;
    return list.map((e) => CustomerAddressModel.fromJson(e as Map<String, dynamic>).toEntity()).toList();
  }

  Future<CustomerAddress> create(CustomerAddressDTO dto) async {
    final res = await _dio.post<Map<String, dynamic>>(ApiConstants.customersMeAddresses, data: dto.toJson());
    return CustomerAddressModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
  }

  Future<CustomerAddress> update(String id, CustomerAddressDTO dto) async {
    final res = await _dio.put<Map<String, dynamic>>('${ApiConstants.customersMeAddresses}/$id', data: dto.toJson());
    return CustomerAddressModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
  }

  Future<void> delete(String id) async {
    await _dio.delete<void>('${ApiConstants.customersMeAddresses}/$id');
  }

  Future<CustomerAddress> setDefault(String id) async {
    final res = await _dio.patch<Map<String, dynamic>>('${ApiConstants.customersMeAddresses}/$id/default');
    return CustomerAddressModel.fromJson(res.data!['data'] as Map<String, dynamic>).toEntity();
  }
}
