/// Ingredient amount for display: at most [decimals] decimals, trailing zeros
/// dropped (500.0 → "500", 0.25 → "0.25", 0.005 → "0.005"). The default 3 is
/// what the backend keeps. Same dot separator as the recipe detail's
/// ingredient quantities.
String formatQuantity(num value, {int decimals = 3}) {
  final fixed = value.toStringAsFixed(decimals);
  return fixed.contains('.') ? fixed.replaceFirst(RegExp(r'\.?0+$'), '') : fixed;
}

/// A count or percentage in running text, with the Vietnamese decimal comma
/// (12.5 → "12,5").
String formatVnNumber(num value) => formatQuantity(value).replaceAll('.', ',');

/// "500 g", or just "500" without a unit.
String formatAmount(num value, String? unitName) {
  final quantity = formatQuantity(value);
  return unitName == null || unitName.isEmpty ? quantity : '$quantity $unitName';
}

/// Parses what a customer typed as an amount, accepting "," as the decimal
/// separator. Null when blank or not a number.
double? parseQuantity(String text) {
  final trimmed = text.trim().replaceAll(',', '.');
  if (trimmed.isEmpty) return null;
  return double.tryParse(trimmed);
}
