import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Khám phá" tab. Mirrors `src/pages/recipes/Recipes.tsx`.
class LearnerExploreScreen extends StatelessWidget {
  const LearnerExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Khám phá', icon: Icons.explore_outlined);
  }
}
