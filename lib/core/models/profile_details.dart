enum SkillLevel { beginner, intermediate, advanced }

class Hobby {
  const Hobby({required this.id, required this.name});

  final String id;
  final String name;

  factory Hobby.fromJson(Map<String, dynamic> json) {
    return Hobby(id: json['id'] as String, name: json['name'] as String);
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// Customer-specific profile fields beyond the base [UserProfile] (phone,
/// address, baking skill level, hobbies). Mutable since there is no backend
/// yet — fields are edited in place on the mock instance.
class CustomerProfileDetails {
  CustomerProfileDetails({
    required this.phone,
    required this.address,
    this.skillLevel = SkillLevel.beginner,
    this.hobbies = const [],
  });

  String phone;
  String address;
  SkillLevel skillLevel;
  List<Hobby> hobbies;
}
