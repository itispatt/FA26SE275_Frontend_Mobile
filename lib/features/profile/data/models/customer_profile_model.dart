import '../../domain/entities/customer_profile.dart';

/// The backend sends/accepts skill level as an upper-case string
/// (`BEGINNER`/`INTERMEDIATE`/`ADVANCED`); the enum's Dart names are
/// lower-case, so every wire boundary goes through these two helpers rather
/// than `.name`/`SkillLevel.values.byName` directly. Null (or an unknown
/// value) means the customer hasn't chosen a level yet.
SkillLevel? skillLevelFromJson(String? value) {
  for (final level in SkillLevel.values) {
    if (level.name.toUpperCase() == value?.toUpperCase()) return level;
  }
  return null;
}

String skillLevelToJson(SkillLevel level) => level.name.toUpperCase();

/// Same upper-case convention as skill level: `MALE`/`FEMALE`/`OTHER`. Any
/// other stored string maps to null (shown as "not set").
Gender? genderFromJson(String? value) {
  for (final gender in Gender.values) {
    if (gender.name.toUpperCase() == value?.toUpperCase()) return gender;
  }
  return null;
}

String genderToJson(Gender gender) => gender.name.toUpperCase();

/// Anything but the vegetarian value (null from an older BE, or a diet this
/// build doesn't know) reads as no restriction.
DietPreference dietPreferenceFromJson(String? value) =>
    value == 'LACTO_OVO_VEGETARIAN' ? DietPreference.lactoOvoVegetarian : DietPreference.none;

String dietPreferenceToJson(DietPreference diet) => switch (diet) {
  DietPreference.none => 'NONE',
  DietPreference.lactoOvoVegetarian => 'LACTO_OVO_VEGETARIAN',
};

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
