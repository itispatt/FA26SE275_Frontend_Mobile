import '../../domain/entities/customer_profile.dart';
import 'customer_profile_model.dart';

/// Partial update for the customer profile — all fields optional since only
/// what changed should be sent. [ProfileService.update] applies whichever
/// fields are non-null on top of the current profile.
class UpdateProfileDTO {
  const UpdateProfileDTO({this.phone, this.address, this.skillLevel, this.hobbyIds});

  final String? phone;
  final String? address;
  final SkillLevel? skillLevel;
  final List<String>? hobbyIds;

  Map<String, dynamic> toJson() => {
    if (phone != null) 'phone': phone,
    if (address != null) 'address': address,
    if (skillLevel != null) 'skillLevel': skillLevelToJson(skillLevel!),
    if (hobbyIds != null) 'hobbyIds': hobbyIds,
  };
}
