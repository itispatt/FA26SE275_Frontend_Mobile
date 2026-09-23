/// Spacing scale mirrored from Tailwind CSS v4's default spacing scale
/// (the web app does not override it — no `tailwind.config.js`/`@theme`
/// spacing tokens were found in `FA26SE275_Frontend/src/styles/globals.css`).
/// Tailwind's default unit is 0.25rem = 4px.
class AppSpacing {
  AppSpacing._();

  static const double px = 1.0;
  static const double xs = 4.0; // space-1
  static const double sm = 8.0; // space-2
  static const double md = 12.0; // space-3
  static const double base = 16.0; // space-4
  static const double lg = 24.0; // space-6
  static const double xl = 32.0; // space-8
  static const double xxl = 40.0; // space-10
  static const double xxxl = 48.0; // space-12
  static const double huge = 64.0; // space-16

  /// Standard page/screen horizontal padding used across role shells.
  static const double screenPadding = base;
}
