import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/customer_profile.dart';
import '../models/customer_profile_model.dart';
import '../models/update_profile_dto.dart';

/// Class-based service for the customer's own profile. Mock-backed until a
/// real backend exists — holds one mutable "current profile" instance that
/// `update` mutates via `copyWith`, the same pattern [OrderService] uses.
class ProfileService {
  ProfileService() : _dio = DioClient.instance.dio;

  // ignore: unused_field
  final Dio _dio;

  final List<HobbyModel> _allHobbies = const [
    HobbyModel(id: 'h1', name: 'Bread'),
    HobbyModel(id: 'h2', name: 'Cakes'),
    HobbyModel(id: 'h3', name: 'Cookies'),
    HobbyModel(id: 'h4', name: 'Pastry'),
    HobbyModel(id: 'h5', name: 'Croissants'),
    HobbyModel(id: 'h6', name: 'Decorating'),
  ];

  late CustomerProfileModel _profile = CustomerProfileModel(
    phone: '0901234567',
    address: '123 Nguyen Trai, District 5, Ho Chi Minh City',
    skillLevel: SkillLevel.intermediate,
    hobbies: _allHobbies.take(2).toList(),
  );

  Future<CustomerProfile> get() async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.profile);`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      return _profile.toEntity();
    } catch (e) {
      throw Exception('Failed to load profile: $e');
    }
  }

  Future<CustomerProfile> update(UpdateProfileDTO dto) async {
    try {
      // TODO: replace with `final res = await _dio.patch(ApiConstants.profile, data: dto.toJson());`
      await Future<void>.delayed(const Duration(milliseconds: 250));
      final hobbies = dto.hobbyIds == null
          ? null
          : _allHobbies.where((h) => dto.hobbyIds!.contains(h.id)).toList();
      _profile = _profile.copyWith(
        phone: dto.phone,
        address: dto.address,
        skillLevel: dto.skillLevel,
        hobbies: hobbies,
      );
      return _profile.toEntity();
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  Future<List<Hobby>> getAllHobbies() async {
    try {
      // TODO: replace with `final res = await _dio.get(ApiConstants.hobbies);`
      await Future<void>.delayed(const Duration(milliseconds: 150));
      return _allHobbies.map((h) => h.toEntity()).toList();
    } catch (e) {
      throw Exception('Failed to load hobbies: $e');
    }
  }
}
