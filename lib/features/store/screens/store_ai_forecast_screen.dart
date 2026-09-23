import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "AI Dự báo" tab. Mirrors `src/pages/store/DemandForecasting.tsx`.
class StoreAiForecastScreen extends StatelessWidget {
  const StoreAiForecastScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'AI Dự báo', icon: Icons.auto_graph_outlined);
  }
}
