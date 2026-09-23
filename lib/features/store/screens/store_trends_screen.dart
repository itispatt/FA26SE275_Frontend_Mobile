import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Xu hướng" tab. Mirrors `src/pages/store/CampaignAnalytics.tsx`.
class StoreTrendsScreen extends StatelessWidget {
  const StoreTrendsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Xu hướng', icon: Icons.trending_up_outlined);
  }
}
