import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "Chiến dịch" tab. Mirrors `src/pages/store/Campaigns.tsx`.
class StoreCampaignsScreen extends StatelessWidget {
  const StoreCampaignsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Chiến dịch', icon: Icons.campaign_outlined);
  }
}
