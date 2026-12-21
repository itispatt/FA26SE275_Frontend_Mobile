import '../../domain/entities/customer_profile.dart';

/// Partial update for the customer profile. For every field, `null` means
/// "leave unchanged". For the `/users/me` string fields ([phone], [address],
/// [dateOfBirth], [gender]) an empty string means "clear it" — the service
/// sends `null` for those, never `""`.
class UpdateProfileDTO {
  const UpdateProfileDTO({
    this.phone,
    this.address,
    this.dateOfBirth,
    this.gender,
    this.skillLevel,
    this.hobbyIds,
    this.allergenIds,
    this.dietPreference,
  });

  final String? phone;
  final String? address;

  /// `yyyy-MM-dd`, or `''` to clear.
  final String? dateOfBirth;

  /// `MALE`/`FEMALE`/`OTHER` (see `genderToJson`), or `''` to clear.
  final String? gender;
  final SkillLevel? skillLevel;
  final List<String>? hobbyIds;

  /// Replaces the whole declared list (`[]` clears it, max 20).
  final List<String>? allergenIds;
  final DietPreference? dietPreference;

  bool get touchesUsersMe => phone != null || address != null || dateOfBirth != null || gender != null;
}
