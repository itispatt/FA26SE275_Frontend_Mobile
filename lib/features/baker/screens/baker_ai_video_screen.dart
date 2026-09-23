import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// "AI Video" tab. No web equivalent exists at all — this is a mobile-only
/// feature per the task spec. See inconsistency notes.
class BakerAiVideoScreen extends StatelessWidget {
  const BakerAiVideoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'AI Video', icon: Icons.video_camera_back_outlined);
  }
}
