import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

/// Mirrors `src/pages/auth/Register.tsx`.
class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Create account', icon: Icons.person_add_alt_outlined);
  }
}
