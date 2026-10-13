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
}
