/// A substance a customer can declare an allergy to (BE `AllergenResponse`).
/// Shared by the profile (what the customer declared) and recipes (what a
/// recipe contains, and the overlap with the customer's list).
///
/// [active] is false once an admin stops using it: it then disappears from
/// `GET /allergens`, but stays on any profile or ingredient that already had it.
class Allergen {
  const Allergen({required this.id, required this.name, this.description, this.active = true});

  final String id;
  final String name;
  final String? description;
  final bool active;

  @override
  bool operator ==(Object other) => other is Allergen && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// What a picker offers: the [active] allergens in the backend's order (sorted
/// for Vietnamese, which Dart's `compareTo` isn't), then those of [declared]
/// no longer in use, so saving doesn't silently drop them.
List<Allergen> mergeAllergens(List<Allergen> active, List<Allergen> declared) => {...active, ...declared}.toList();
