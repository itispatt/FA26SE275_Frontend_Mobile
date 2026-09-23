import 'package:flutter/material.dart';

/// Type scale mirrored from Tailwind CSS v4's default `text-*` sizes.
/// The web app does not set a custom `font-family` (no Google Fonts link in
/// `index.html`, no `font-sans` override in globals.css), so shadcn/ui falls
/// back to the Tailwind default system font stack. We mirror that by using
/// Flutter's platform default (no explicit `fontFamily` set) rather than
/// bundling a webfont — see the inconsistency notes for why this is a risk.
class AppTypography {
  AppTypography._();

  static const double xs = 12.0; // text-xs
  static const double sm = 14.0; // text-sm
  static const double base = 16.0; // text-base
  static const double lg = 18.0; // text-lg
  static const double xl = 20.0; // text-xl
  static const double xl2 = 24.0; // text-2xl
  static const double xl3 = 30.0; // text-3xl
  static const double xl4 = 36.0; // text-4xl

  static const FontWeight normal = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semibold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;

  static TextTheme textTheme(Color foreground, Color muted) {
    return TextTheme(
      displaySmall: TextStyle(fontSize: xl4, fontWeight: bold, color: foreground),
      headlineLarge: TextStyle(fontSize: xl3, fontWeight: bold, color: foreground),
      headlineMedium: TextStyle(fontSize: xl2, fontWeight: semibold, color: foreground),
      headlineSmall: TextStyle(fontSize: xl, fontWeight: semibold, color: foreground),
      titleLarge: TextStyle(fontSize: lg, fontWeight: semibold, color: foreground),
      titleMedium: TextStyle(fontSize: base, fontWeight: medium, color: foreground),
      titleSmall: TextStyle(fontSize: sm, fontWeight: medium, color: foreground),
      bodyLarge: TextStyle(fontSize: base, fontWeight: normal, color: foreground),
      bodyMedium: TextStyle(fontSize: sm, fontWeight: normal, color: foreground),
      bodySmall: TextStyle(fontSize: xs, fontWeight: normal, color: muted),
      labelLarge: TextStyle(fontSize: sm, fontWeight: medium, color: foreground),
      labelMedium: TextStyle(fontSize: xs, fontWeight: medium, color: foreground),
      labelSmall: TextStyle(fontSize: xs, fontWeight: medium, color: muted),
    );
  }
}
