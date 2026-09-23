import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Công thức" tab. Mirrors `src/pages/baker/MyRecipes.tsx`.
class BakerRecipesScreen extends StatelessWidget {
  const BakerRecipesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Công thức', icon: Icons.menu_book_outlined);
  }
}
