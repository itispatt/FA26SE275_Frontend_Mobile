import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../../features/profile/domain/entities/customer_profile.dart';
import '../../features/profile/data/models/allergen_model.dart';
import '../../features/profile/data/models/customer_profile_model.dart';
import '../../features/profile/data/models/update_profile_dto.dart';

/// Class-based service for the customer's own profile. The real backend
/// splits this across two resources — `/users/me` (phone, address, date of
/// birth, gender) and `/customers/me` (skillLevel, hobbies, allergens, diet) — so
/// [get]/[update] fan out to both and merge the result into one
/// [CustomerProfile].
class ProfileService {
  ProfileService({Dio? dio}) : _dio = dio ?? DioClient.instance.dio;

  final Dio _dio;

  /// Bumped when the customer's allergens or diet may have changed: the backend
  /// picks other recipes for them, so a screen showing recommendations reloads.
  /// Static because every screen makes its own service.
  static final ValueNotifier<int> recommendationInputs = ValueNotifier(0);

  /// Tail of the queue of writes to the customer's own row, see
  /// [_writeCustomerRow].
  Future<void> _customerRowWrites = Future.value();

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

  /// The PUTs below hit different backend resources and don't depend on each
  /// other, so they run concurrently instead of one after another — except
  /// skill level and diet, see [_writeCustomerRow].
  Future<CustomerProfile> update(UpdateProfileDTO dto) async {
    final updates = <Future<void>>[];
    if (dto.touchesUsersMe) {
      updates.add(_updateUsersMe(dto));
    }
    if (dto.skillLevel != null) {
      updates.add(
        _writeCustomerRow(ApiConstants.customersMe, {'skillLevel': skillLevelToJson(dto.skillLevel!)}),
      );
    }
    if (dto.dietPreference != null) {
      updates.add(
        _writeCustomerRow(ApiConstants.customersMeDiet, {'dietPreference': dietPreferenceToJson(dto.dietPreference!)}),
      );
    }
    if (dto.hobbyIds != null) {
      updates.add(_dio.put<void>(ApiConstants.customersMeHobbies, data: {'hobbyIds': dto.hobbyIds}).then((_) {}));
    }
    if (dto.allergenIds != null) {
      updates.add(
        _dio.put<void>(ApiConstants.customersMeAllergens, data: {'allergenIds': dto.allergenIds}).then((_) {}),
      );
    }
    try {
      await Future.wait(updates);
    } finally {
      // Even on failure: one of the writes may have gone through.
      if (dto.allergenIds != null || dto.dietPreference != null) recommendationInputs.value++;
    }
    return get();
  }

  /// Skill level and diet are two columns of the same backend row, and the
  /// backend writes the whole row back each time without a version check: two
  /// PUTs in flight together can undo one another. So they go one at a time.
  Future<void> _writeCustomerRow(String path, Map<String, dynamic> body) {
    final write = _customerRowWrites.then((_) => _dio.put<void>(path, data: body)).then<void>((_) {});
    // A failed write is reported to its own caller and must not block the next.
    _customerRowWrites = write.catchError((_) {});
    return write;
  }

  /// Only the diet, for screens that don't need the whole profile.
  Future<DietPreference> getDietPreference() async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.customersMe);
    return dietPreferenceFromJson((res.data!['data'] as Map<String, dynamic>)['dietPreference'] as String?);
  }

  /// The backend's PUT /users/me is a full replace — any field left out of
  /// the body gets set to null server-side. Fetch the current record first
  /// so fields this update doesn't touch survive it.
  Future<void> _updateUsersMe(UpdateProfileDTO dto) async {
    final currentRes = await _dio.get<Map<String, dynamic>>(ApiConstants.usersMe);
    final current = currentRes.data!['data'] as Map<String, dynamic>;
    await _dio.put<void>(ApiConstants.usersMe, data: {
      'fullName': current['fullName'],
      'phone': _pick(dto.phone, current['phone']),
      'address': _pick(dto.address, current['address']),
      'dateOfBirth': _pick(dto.dateOfBirth, current['dateOfBirth']),
      'gender': _pick(dto.gender, current['gender']),
    });
  }

  /// `null` keeps the current value; a blank string clears the field, sent
  /// as `null` rather than `""` (BE guide: "Ô trống nên gửi null").
  static Object? _pick(String? next, Object? current) {
    if (next == null) return current;
    final trimmed = next.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<List<Hobby>> getAllHobbies() async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.hobbies);
    final list = res.data!['data'] as List;
    return list.map((e) => HobbyModel.fromJson(e as Map<String, dynamic>).toEntity()).toList();
  }

  /// `GET /api/v1/allergens` — active allergens only, sorted by name. Empty
  /// right after a deploy until an admin fills the catalog.
  Future<List<Allergen>> getAllAllergens() async {
    final res = await _dio.get<Map<String, dynamic>>(ApiConstants.allergens);
    return allergenListFromJson(res.data!['data']);
  }

  CustomerProfile _merge(Map<String, dynamic> usersMe, Map<String, dynamic> customersMe) {
    return CustomerProfile(
      phone: usersMe['phone'] as String? ?? '',
      address: usersMe['address'] as String? ?? '',
      dateOfBirth: usersMe['dateOfBirth'] as String?,
      gender: genderFromJson(usersMe['gender'] as String?),
      skillLevel: skillLevelFromJson(customersMe['skillLevel'] as String?),
      hobbies: ((customersMe['hobbies'] as List?) ?? const [])
          .map((e) => HobbyModel.fromJson(e as Map<String, dynamic>).toEntity())
          .toList(),
      allergens: allergenListFromJson(customersMe['allergens']),
      dietPreference: dietPreferenceFromJson(customersMe['dietPreference'] as String?),
    );
  }
}
