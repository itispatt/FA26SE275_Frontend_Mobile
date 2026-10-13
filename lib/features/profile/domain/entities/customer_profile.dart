enum SkillLevel { beginner, intermediate, advanced }

/// A hobby the customer can select, nested here rather than as a separate
/// DTO since it's never fetched/paginated independently of a profile.
class Hobby {
  const Hobby({required this.id, required this.name});

  final String id;
  final String name;
}

/// Domain entity — what the presentation layer reads. Immutable (unlike the
/// old `CustomerProfileDetails`, which was mutated in place with no backend);
/// edits now go through [ProfileService.update] and replace this instance.
class CustomerProfile {
  const CustomerProfile({
    required this.phone,
    required this.address,
    this.skillLevel = SkillLevel.beginner,
    this.hobbies = const [],
  });

  final String phone;
  final String address;
  final SkillLevel skillLevel;
  final List<Hobby> hobbies;

  CustomerProfile copyWith({String? phone, String? address, SkillLevel? skillLevel, List<Hobby>? hobbies}) {
    return CustomerProfile(
      phone: phone ?? this.phone,
      address: address ?? this.address,
      skillLevel: skillLevel ?? this.skillLevel,
      hobbies: hobbies ?? this.hobbies,
    );
  }
}
