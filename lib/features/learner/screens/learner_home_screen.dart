import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Trang chủ" tab. No direct web equivalent — closest analog is the shared
/// `src/pages/dashboard/BakerDashboard.tsx`, since the web has no separate
/// learner role. See inconsistency notes.
class LearnerHomeScreen extends StatelessWidget {
  const LearnerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Trang chủ', icon: Icons.home_outlined);
  }
}
