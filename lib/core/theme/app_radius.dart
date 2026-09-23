/// Border-radius scale mirrored from the web app's `--radius` custom
/// property and its derived `--radius-*` scale in globals.css:
///   --radius: 0.75rem (base = "lg")
///   sm = radius * 0.6, md = radius * 0.8, lg = radius, xl = radius * 1.4,
///   2xl = radius * 1.8, 3xl = radius * 2.2, 4xl = radius * 2.6
/// 1rem == 16px, matching the web's root font size.
class AppRadius {
  AppRadius._();

  static const double _base = 12.0; // 0.75rem

  static const double sm = _base * 0.6; // 7.2
  static const double md = _base * 0.8; // 9.6
  static const double lg = _base; // 12.0 — default control/card radius
  static const double xl = _base * 1.4; // 16.8
  static const double xxl = _base * 1.8; // 21.6
  static const double xxxl = _base * 2.2; // 26.4
  static const double xxxxl = _base * 2.6; // 31.2

  /// Fully round (pills / badges), matches Tailwind's `rounded-full`.
  static const double full = 999.0;
}
