import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// Mirrors `src/pages/dashboard/StoreDashboard.tsx`.
class StoreDashboardScreen extends StatelessWidget {
  const StoreDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Dashboard', icon: Icons.dashboard_outlined);
  }
}
