import '../../domain/entities/baker_staff_profile.dart';

class BakerStaffProfileModel {
  const BakerStaffProfileModel({
    required this.id,
    required this.name,
    required this.bio,
    this.avatarUrl,
    this.recipeIds = const [],
  });

  final String id;
  final String name;
  final String bio;
  final String? avatarUrl;
  final List<String> recipeIds;

  factory BakerStaffProfileModel.fromJson(Map<String, dynamic> json) {
    return BakerStaffProfileModel(
      id: json['id'] as String,
      name: json['name'] as String,
      bio: json['bio'] as String,
      avatarUrl: json['avatarUrl'] as String?,
      recipeIds: (json['recipeIds'] as List?)?.cast<String>() ?? const [],
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'bio': bio, 'avatarUrl': avatarUrl, 'recipeIds': recipeIds};

  BakerStaffProfile toEntity() {
    return BakerStaffProfile(id: id, name: name, bio: bio, avatarUrl: avatarUrl, recipeIds: recipeIds);
  }
}
