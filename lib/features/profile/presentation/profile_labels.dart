import '../domain/entities/customer_profile.dart';

/// Vietnamese display labels shared by the profile and profile-completion
/// screens, so both describe skill level and gender the same way.
String skillLevelLabel(SkillLevel? level) {
  switch (level) {
    case SkillLevel.beginner:
      return 'Mới bắt đầu';
    case SkillLevel.intermediate:
      return 'Trung bình';
    case SkillLevel.advanced:
      return 'Nâng cao';
    case null:
      return 'Chưa chọn';
  }
}

String skillLevelDescription(SkillLevel level) {
  switch (level) {
    case SkillLevel.beginner:
      return 'Mới làm quen, ưu tiên công thức đơn giản, ít bước.';
    case SkillLevel.intermediate:
      return 'Đã làm được các loại bánh cơ bản, muốn thử món khó hơn.';
    case SkillLevel.advanced:
      return 'Thành thạo kỹ thuật, sẵn sàng với công thức phức tạp.';
  }
}

String dietPreferenceLabel(DietPreference diet) => switch (diet) {
  DietPreference.none => 'Ăn mọi món',
  DietPreference.lactoOvoVegetarian => 'Ăn chay (có trứng, sữa)',
};

String genderLabel(Gender? gender) {
  switch (gender) {
    case Gender.male:
      return 'Nam';
    case Gender.female:
      return 'Nữ';
    case Gender.other:
      return 'Khác';
    case null:
      return 'Chưa chọn';
  }
}

/// `yyyy-MM-dd` (backend) → `dd/MM/yyyy` (display). Unparseable values are
/// shown as-is rather than dropped.
String formatDateOfBirth(String? value) {
  if (value == null || value.isEmpty) return 'Chưa chọn';
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}

/// `DateTime` → `yyyy-MM-dd`, the format the backend stores.
String dateOfBirthToJson(DateTime date) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)}';
}
