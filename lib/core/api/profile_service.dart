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
    final results = await Future.wait([
      _dio.get<Map<String, dynamic>>(ApiConstants.usersMe),
      _dio.get<Map<String, dynamic>>(ApiConstants.customersMe),
    ]);
    return _merge(
      results[0].data!['data'] as Map<String, dynamic>,
      results[1].data!['data'] as Map<String, dynamic>,
    );
  }

  /// The three PUTs below hit different backend resources and don't depend
  /// on each other, so they run concurrently instead of one after another.
  Future<CustomerProfile> update(UpdateProfileDTO dto) async {
    final updates = <Future<void>>[];
    if (dto.phone != null || dto.address != null) {
      updates.add(_updateUsersMe(dto));
    }
    if (dto.skillLevel != null) {
      updates.add(
        _dio.put<void>(ApiConstants.customersMe, data: {'skillLevel': skillLevelToJson(dto.skillLevel!)}).then((_) {}),
      );
    }
    if (dto.hobbyIds != null) {
      updates.add(_dio.put<void>(ApiConstants.customersMeHobbies, data: {'hobbyIds': dto.hobbyIds}).then((_) {}));
    }
    await Future.wait(updates);
    return get();
  }

  /// The backend's PUT /users/me is a full replace — any field left out of
  /// the body gets set to null server-side. Fetch the current record first
  /// so fullName/dateOfBirth/gender survive a phone/address edit.
  Future<void> _updateUsersMe(UpdateProfileDTO dto) async {
    final currentRes = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
    final current = currentRes.data!['data'] as Map<String, dynamic>;
    await _dio.put<void>(ApiConstants.usersMe, data: {
      'fullName': current['fullName'],
      'phone': dto.phone ?? current['phone'],
      'address': dto.address ?? current['address'],
      'dateOfBirth': current['dateOfBirth'],
      'gender': current['gender'],
    });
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
