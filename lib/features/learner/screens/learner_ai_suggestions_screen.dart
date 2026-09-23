import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Gợi ý AI" tab. Closest web analog is
/// `src/pages/baker/RecipeRecommendations.tsx`, which is explicitly marked
/// as illustrative-only (AI engine not connected) — see inconsistency notes.
class LearnerAiSuggestionsScreen extends StatelessWidget {
  const LearnerAiSuggestionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Gợi ý AI', icon: Icons.auto_awesome_outlined);
  }
}
