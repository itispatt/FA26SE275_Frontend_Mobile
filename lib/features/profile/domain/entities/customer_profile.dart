import 'allergen.dart';

export 'allergen.dart';

enum SkillLevel { beginner, intermediate, advanced }

/// Gender values the app sends. The backend stores a free-form string, so
/// the mobile app standardizes on these three (matches the BE auth guide).
enum Gender { male, female, other }

/// Backend `DietPreference`. Lacto-ovo: no meat or fish, but eggs and milk are
/// fine.
enum DietPreference { none, lactoOvoVegetarian }

/// A hobby the customer can select, nested here rather than as a separate
/// DTO since it's never fetched/paginated independently of a profile.
class Hobby {
  const Hobby({required this.id, required this.name});

  final String id;
  final String name;
}

/// Domain entity — what the presentation layer reads. Immutable; edits go
/// through [ProfileService.update] and replace this instance.
///
/// [skillLevel] is null until the customer picks one (the backend returns
/// `skillLevel: null`), which is what tells profile completion it's missing.
/// [dateOfBirth] is the backend's `yyyy-MM-dd` string; [gender] is null when
/// unset or when the stored value isn't one of [Gender].
class CustomerProfile {
  const CustomerProfile({
    required this.phone,
    required this.address,
    this.dateOfBirth,
    this.gender,
    this.skillLevel,
    this.hobbies = const [],
    this.allergens = const [],
    this.dietPreference = DietPreference.none,
  });

  final String phone;
  final String address;
  final String? dateOfBirth;
  final Gender? gender;
  final SkillLevel? skillLevel;
  final List<Hobby> hobbies;

  /// Declared allergies; may include ones an admin has since deactivated
  /// ([Allergen.active] false), which the BE keeps until the customer removes them.
  final List<Allergen> allergens;

  /// [DietPreference.none] until the customer picks one.
  final DietPreference dietPreference;
}
