import '../../domain/entities/customer_profile.dart';

/// The backend sends/accepts skill level as an upper-case string
/// (`BEGINNER`/`INTERMEDIATE`/`ADVANCED`); the enum's Dart names are
/// lower-case, so every wire boundary goes through these two helpers rather
/// than `.name`/`SkillLevel.values.byName` directly.
SkillLevel skillLevelFromJson(String? value) {
  return SkillLevel.values.firstWhere((s) => s.name.toUpperCase() == value?.toUpperCase(), orElse: () => SkillLevel.beginner);
}

String skillLevelToJson(SkillLevel level) => level.name.toUpperCase();

/// Data-layer model for a single hobby: owns `fromJson`/`toJson` and maps to
/// the domain [Hobby] via [toEntity].
class HobbyModel {
  const HobbyModel({required this.id, required this.name});

  final String id;
  final String name;

  // The public `/api/v1/hobbies` response also has `description`/`active`
  // fields, but neither the domain [Hobby] entity nor the profile screen
  // needs them (a customer's own hobby list only ever shows active ones).
  factory HobbyModel.fromJson(Map<String, dynamic> json) {
    return HobbyModel(id: json['id'] as String, name: json['name'] as String);
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  Hobby toEntity() => Hobby(id: id, name: name);
}

/// Data-layer model: owns `fromJson`/`toJson` and maps to the domain
/// [CustomerProfile] entity via [toEntity].
class CustomerProfileModel {
  const CustomerProfileModel({
    required this.phone,
    required this.address,
    this.skillLevel = SkillLevel.beginner,
    this.hobbies = const [],
  });

  final String phone;
  final String address;
  final SkillLevel skillLevel;
  final List<HobbyModel> hobbies;

  factory CustomerProfileModel.fromJson(Map<String, dynamic> json) {
    return CustomerProfileModel(
      phone: json['phone'] as String? ?? '',
      address: json['address'] as String? ?? '',
      skillLevel: skillLevelFromJson(json['skillLevel'] as String?),
      hobbies: (json['hobbies'] as List? ?? const []).map((e) => HobbyModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'phone': phone,
    'address': address,
    'skillLevel': skillLevelToJson(skillLevel),
    'hobbies': hobbies.map((e) => e.toJson()).toList(),
  };

  CustomerProfileModel copyWith({String? phone, String? address, SkillLevel? skillLevel, List<HobbyModel>? hobbies}) {
    return CustomerProfileModel(
      phone: phone ?? this.phone,
      address: address ?? this.address,
      skillLevel: skillLevel ?? this.skillLevel,
      hobbies: hobbies ?? this.hobbies,
    );
  }

  CustomerProfile toEntity() {
    return CustomerProfile(
      phone: phone,
      address: address,
      skillLevel: skillLevel,
      hobbies: hobbies.map((e) => e.toEntity()).toList(),
    );
  }
}
