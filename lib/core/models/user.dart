class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    this.avatarUrl,
    this.bookmarkedRecipeIds = const [],
  });

  final String id;
  final String name;
  final String email;
  final String? avatarUrl;
  final List<String> bookmarkedRecipeIds;

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      email: json['email'] as String,
      avatarUrl: json['avatarUrl'] as String?,
      bookmarkedRecipeIds: (json['bookmarkedRecipeIds'] as List?)?.cast<String>() ?? const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'avatarUrl': avatarUrl,
        'bookmarkedRecipeIds': bookmarkedRecipeIds,
      };
}

/// Public profile of a BakerStaff (web-only role; customers only ever see
/// their published recipes, never their management tools).
class BakerStaffProfile {
  const BakerStaffProfile({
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

  factory BakerStaffProfile.fromJson(Map<String, dynamic> json) {
    return BakerStaffProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      bio: json['bio'] as String,
      avatarUrl: json['avatarUrl'] as String?,
      recipeIds: (json['recipeIds'] as List?)?.cast<String>() ?? const [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'bio': bio,
        'avatarUrl': avatarUrl,
        'recipeIds': recipeIds,
      };
}
