import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Đã lưu" tab. Mirrors `src/pages/recipes/Favorites.tsx`.
class LearnerSavedScreen extends StatelessWidget {
  const LearnerSavedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Đã lưu', icon: Icons.bookmark_border);
  }
}
