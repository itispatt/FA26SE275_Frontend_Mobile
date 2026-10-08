import 'package:flutter/material.dart';
import '../../../shared/widgets/placeholder_screen.dart';

<<<<<<< Updated upstream
/// Mirrors `src/pages/auth/Register.tsx`.
class RegisterScreen extends StatelessWidget {
=======
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Mirrors `src/pages/auth/Register.tsx`. Public sign-up on mobile creates a
/// Customer account: details -> email OTP (`/verify-email`) -> Customer home.
class RegisterScreen extends StatefulWidget {
>>>>>>> Stashed changes
  const RegisterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Create account', icon: Icons.person_add_alt_outlined);
  }
}
