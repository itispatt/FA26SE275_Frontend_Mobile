import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// Mirrors `src/pages/dashboard/BakerDashboard.tsx`.
class BakerDashboardScreen extends StatelessWidget {
  const BakerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Dashboard', icon: Icons.dashboard_outlined);
  }
}
