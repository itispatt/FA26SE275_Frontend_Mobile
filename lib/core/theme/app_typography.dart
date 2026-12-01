import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Type scale mirrored from Tailwind CSS v4's default `text-*` sizes.
/// `--font-sans` on mobile is Be Vietnam Pro (web uses Inter) — chosen for
/// crisper strokes and Vietnamese diacritics; used for all UI text, prices,
/// quantities, product copy. `--font-display`
/// is an **intentional mobile divergence**: web uses Calistoga, mobile uses
/// Poppins SemiBold (product decision — mobile wants its own heading
/// identity rather than mirroring web's editorial serif). Use [sans] for
/// body/UI/price text (the app default) and [display] only for
/// landing/onboarding-style headings — never inside dashboard-like
/// list/detail/form screens (cart, orders, profile, prices, quantities).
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

  /// `--font-sans` — Be Vietnam Pro, all UI text/forms/body copy.
  static TextStyle sans({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
  }) => GoogleFonts.beVietnamPro(fontSize: fontSize, fontWeight: fontWeight, color: color);

  /// `--font-display` on mobile — Poppins, marketing/onboarding headings
  /// only (guest landing, auth welcome copy). Never inside list/detail/form
  /// UI. Default weight is `semibold` — Poppins reads thin at `normal` for
  /// a hero heading. Intentionally diverges from web's Calistoga; see the
  /// class doc comment.
  static TextStyle display({
    required double fontSize,
    required Color color,
    FontWeight fontWeight = semibold,
  }) => GoogleFonts.poppins(fontSize: fontSize, fontWeight: fontWeight, color: color);

  static TextTheme textTheme(Color foreground, Color muted) {
    return TextTheme(
      displaySmall: sans(fontSize: xl4, fontWeight: bold, color: foreground),
      headlineLarge: sans(fontSize: xl3, fontWeight: bold, color: foreground),
      headlineMedium: sans(fontSize: xl2, fontWeight: semibold, color: foreground),
      headlineSmall: sans(fontSize: xl, fontWeight: semibold, color: foreground),
      titleLarge: sans(fontSize: lg, fontWeight: semibold, color: foreground),
      titleMedium: sans(fontSize: base, fontWeight: medium, color: foreground),
      titleSmall: sans(fontSize: sm, fontWeight: medium, color: foreground),
      bodyLarge: sans(fontSize: base, fontWeight: normal, color: foreground),
      bodyMedium: sans(fontSize: sm, fontWeight: normal, color: foreground),
      bodySmall: sans(fontSize: xs, fontWeight: normal, color: muted),
      labelLarge: sans(fontSize: sm, fontWeight: medium, color: foreground),
      labelMedium: sans(fontSize: xs, fontWeight: medium, color: foreground),
      labelSmall: sans(fontSize: xs, fontWeight: medium, color: muted),
    );
  }
}
