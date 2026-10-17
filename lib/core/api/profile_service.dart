import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/profile/domain/entities/customer_profile.dart';
import '../../features/profile/data/models/customer_profile_model.dart';
import '../../features/profile/data/models/update_profile_dto.dart';

/// Class-based service for the customer's own profile. The real backend
/// splits this across two resources — `/users/me` (phone, address) and
/// `/customers/me` (skillLevel, hobbies) — so [get]/[update] fan out to both
/// and merge the result into one [CustomerProfile], keeping the shape the
/// presentation layer already expects.
class ProfileService {
  ProfileService() : _dio = DioClient.instance.dio;

  final Dio _dio;

  Future<CustomerProfile> get() async {
    final usersMeRes = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
    final customersMeRes = await _dio.get<Map<String, dynamic>>(ApiConstants.customersMe);
    return _merge(usersMeRes.data!['data'] as Map<String, dynamic>, customersMeRes.data!['data'] as Map<String, dynamic>);
  }

  Future<CustomerProfile> update(UpdateProfileDTO dto) async {
    if (dto.phone != null || dto.address != null) {
      await _dio.put<void>(ApiConstants.usersMe, data: {
        if (dto.phone != null) 'phone': dto.phone,
        if (dto.address != null) 'address': dto.address,
      });
    }
    if (dto.skillLevel != null) {
      await _dio.put<void>(ApiConstants.customersMe, data: {'skillLevel': skillLevelToJson(dto.skillLevel!)});
    }
    if (dto.hobbyIds != null) {
      await _dio.put<void>(ApiConstants.customersMeHobbies, data: {'hobbyIds': dto.hobbyIds});
    }
    return get();
  }

  Future<List<Hobby>> getAllHobbies() async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.hobbies);
    final list = res.data!['data'] as List;
    return list.map((e) => HobbyModel.fromJson(e as Map<String, dynamic>).toEntity()).toList();
  }

  CustomerProfile _merge(Map<String, dynamic> usersMe, Map<String, dynamic> customersMe) {
    return CustomerProfile(
      phone: usersMe['phone'] as String? ?? '',
      address: usersMe['address'] as String? ?? '',
      skillLevel: skillLevelFromJson(customersMe['skillLevel'] as String?),
      hobbies: ((customersMe['hobbies'] as List?) ?? const [])
          .map((e) => HobbyModel.fromJson(e as Map<String, dynamic>).toEntity())
          .toList(),
    );
  }
}
