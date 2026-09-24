import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';

/// Mirrors `src/components/common/Logo.tsx` on the web app.
///
/// Drop the logo image file into `assets/images/logo.png` (already registered
/// in `pubspec.yaml` under `flutter.assets`). Until that file exists, this
/// falls back to a simple chef-hat glyph so the app keeps building/running.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32, this.showLabel = true});

  final double size;
  final bool showLabel;

  static const _assetPath = 'assets/images/logo.png';

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Image.asset(
            _assetPath,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(Icons.soup_kitchen, size: size * 0.55, color: AppColors.primaryForeground),
            ),
          ),
        ),
        if (showLabel) ...[
          const SizedBox(width: 8),
          Text(
            'CrumbTrail',
            style: TextStyle(fontSize: size * 0.5, fontWeight: FontWeight.w600, letterSpacing: -0.2),
          ),
        ],
      ],
    );
  }
}
