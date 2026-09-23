import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Tạo mới" tab. Mirrors `src/pages/recipes/CreateRecipe.tsx`.
class BakerCreateScreen extends StatelessWidget {
  const BakerCreateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Tạo mới', icon: Icons.add_circle_outline);
  }
}
