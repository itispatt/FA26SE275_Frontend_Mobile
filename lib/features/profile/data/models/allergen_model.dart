import '../../domain/entities/allergen.dart';

/// Parses one BE `AllergenResponse`.
Allergen allergenFromJson(Map<String, dynamic> json) {
  return Allergen(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    description: json['description'] as String?,
    active: json['active'] as bool? ?? true,
  );
}

/// Parses a list of `AllergenResponse`; a missing field (older BE, or a
/// response that omits it) is an empty list.
List<Allergen> allergenListFromJson(Object? value) {
  return (value as List? ?? const []).map((e) => allergenFromJson(e as Map<String, dynamic>)).toList();
}
