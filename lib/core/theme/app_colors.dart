import 'package:flutter/material.dart';

/// Color tokens mirrored 1:1 from the web app's CSS custom properties in
/// `FA26SE275_Frontend/src/styles/globals.css` (theme "Kinfolk Lab & Atelier").
///
/// The web tokens are defined in OKLCH; the hex values documented inline in
/// that file are used here since Flutter's [Color] takes sRGB. Keep this
/// file in sync if the web palette changes.
class AppColors {
  AppColors._();

  // ---- Light theme ----------------------------------------------------
  static const Color background = Color(0xFFFFFFFF);
  static const Color foreground = Color(0xFF1F1B1A); // Espresso Roast

  static const Color card = Color(0xFFFFFFFF);
  static const Color cardForeground = foreground;

  static const Color popover = Color(0xFFFFFFFF);
  static const Color popoverForeground = foreground;

  static const Color primary = Color(0xFF9C4A2F); // Toasted Terracotta
  static const Color primaryForeground = Color(0xFFFFFFFF);

  static const Color secondary = Color(0xFFFEA047); // Amber Honey
  static const Color secondaryForeground = Color(0xFF6D3A00);

  static const Color muted = Color(0xFFF5ECEA);
  static const Color mutedForeground = Color(0xFF55433D); // Toasted Walnut

  static const Color accent = Color(0xFF4C6954); // Precision Sage
  static const Color accentForeground = Color(0xFFC6E7CD);

  static const Color destructive = Color(0xFFBA1A1A);
  static const Color destructiveForeground = Color(0xFFFFFFFF);

  /// `--success` (light) — sage-family, AA-adjusted for text on white
  /// (oklch(0.455 0.1050 152.0)).
  /// Use for success status/positive trend — never `Colors.green*`.
  static const Color success = Color(0xFF1B6738);

  /// `--warning` (light) — amber family, AA-adjusted for text on white
  /// (oklch(0.470 0.1400 65.0)). Use for warning text/icons; for fills use
  /// it at 10% alpha like the web `STATUS_TONE_CLASS.warning`.
  static const Color warning = Color(0xFF8E4400);

  /// `--returned` (light) — plum, AA-adjusted for text on white
  /// (oklch(0.450 0.1300 335.0)). For goods sent back to the shop.
  static const Color returned = Color(0xFF7F3471);

  /// `--active` (light) — slate blue, AA-adjusted for text on white
  /// (oklch(0.450 0.0900 255.0)). For something under way, e.g. being delivered.
  static const Color active = Color(0xFF305686);

  // Material 3 container / surface roles. The web theme was derived from an
  // M3 palette (see the "primary-fixed", "surface-container" comments in
  // globals.css); these are those same source tones, so Material widgets
  // that read container roles (dialogs, menus, tonal buttons, nav
  // indicators) stay on-brand instead of falling back to M3 defaults.
  static const Color primaryContainer = Color(0xFFFFDBD0); // primary-fixed
  static const Color onPrimaryContainer = Color(0xFF3A0B00);
  static const Color secondaryContainer = Color(0xFFFFDCC2);
  static const Color onSecondaryContainer = secondaryForeground;
  static const Color tertiaryContainer = Color(0xFFC6E7CD);
  static const Color onTertiaryContainer = Color(0xFF2F4B37);
  static const Color surfaceContainerLow = Color(0xFFFBF2EF);
  static const Color surfaceContainer = muted; // #f5ecea
  static const Color surfaceContainerHigh = Color(0xFFEFE6E4);
  static const Color surfaceContainerHighest = Color(0xFFEAE1DE);

  static const Color border = Color(0xFFE8E2D9); // Natural Grain
  static const Color input = Color(0xFFF4EFEB);

  /// Outline of a text field. Darker than [border]: the field is white on
  /// white, so the outline is all that marks it.
  static const Color inputBorder = Color(0xFFC9A79D);
  static const Color ring = primary;

  // Chart palette (used for AI/analytics visualizations)
  static const Color chart1 = primary;
  static const Color chart2 = Color(0xFFD9822B);
  static const Color chart3 = Color(0xFF4E6B56);
  static const Color chart4 = Color(0xFF8F4E00);
  static const Color chart5 = destructive;

  // Sidebar / bottom-nav surface — mirrors the web sidebar tokens since the
  // mobile bottom nav plays the same structural role as the web sidebar.
  static const Color sidebar = Color(0xFFFBF2EF);
  static const Color sidebarForeground = foreground;
  static const Color sidebarPrimary = primary;
  static const Color sidebarPrimaryForeground = Color(0xFFFFFFFF);
  static const Color sidebarAccent = Color(0xFFEAE1DE);
  static const Color sidebarAccentForeground = foreground;
  static const Color sidebarBorder = Color(0xFFDBC1BA);
  static const Color sidebarRing = primary;

  // ---- Dark theme (tokens only — not wired into an AppTheme yet) ------
  static const Color backgroundDark = Color(0xFF342F2E);
  static const Color foregroundDark = Color(0xFFF8EFED);
  static const Color cardDark = Color(0xFF3D3533);
  static const Color primaryDark = Color(0xFFFFB59E);
  static const Color primaryForegroundDark = Color(0xFF3A0B00);
  static const Color secondaryDark = Color(0xFFFFB77A);
  static const Color secondaryForegroundDark = Color(0xFF2E1500);
  static const Color mutedDark = Color(0xFF4A3F3C);
  static const Color mutedForegroundDark = Color(0xFFDBC1BA);
  static const Color accentForegroundDark = Color(0xFFCAEBD0);
  static const Color destructiveDark = Color(0xFFFFB4AB);
  static const Color destructiveForegroundDark = Color(0xFF690005);
  static const Color returnedDark = Color(0xFFE9AEDB);
  static const Color activeDark = Color(0xFFA1C7F8);
  static const Color borderDark = Color(0xFF55433D);
  static const Color inputDark = Color(0xFF4A3F3C);
}
