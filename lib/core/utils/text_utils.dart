/// Maps each Vietnamese accented character to its unaccented base letter.
final Map<String, String> _accentMap = {
  for (final ch in 'àáạảãâầấậẩẫăằắặẳẵ'.split('')) ch: 'a',
  for (final ch in 'èéẹẻẽêềếệểễ'.split('')) ch: 'e',
  for (final ch in 'ìíịỉĩyỳýỵỷỹ'.split('')) ch: 'i',
  for (final ch in 'òóọỏõôồốộổỗơờớợởỡ'.split('')) ch: 'o',
  for (final ch in 'ùúụủũưừứựửữ'.split('')) ch: 'u',
  'đ': 'd',
};

/// Lowercases and strips Vietnamese diacritics so values like "cà phê" and
/// "ca phe" normalize to the same string for comparison. Also folds "y" into
/// "i" (bánh mỳ == bánh mì), which can over-match in rare cases (e.g. "tay"
/// vs "tai") but matches how people actually type Vietnamese.
String normalizeForSearch(String input) {
  final buffer = StringBuffer();
  for (final rune in input.toLowerCase().runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_accentMap[ch] ?? ch);
  }
  return buffer.toString().trim();
}

/// Accent- and case-insensitive substring match; an empty [query] matches
/// everything.
bool matchesSearch(String haystack, String query) {
  final normalizedQuery = normalizeForSearch(query);
  if (normalizedQuery.isEmpty) return true;
  return normalizeForSearch(haystack).contains(normalizedQuery);
}
