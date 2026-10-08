import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
<<<<<<< Updated upstream
import '../../../core/constants/app_role.dart';
=======
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/mock_auth_service.dart';
import '../../../core/l10n/locale_controller.dart';
>>>>>>> Stashed changes
import '../../../core/routing/auth_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';

<<<<<<< Updated upstream
/// Mirrors `src/pages/auth/Login.tsx`.
///
/// No real auth backend is wired up yet, so this stub lets you pick which
/// role to sign in as — that's what exercises the role-based router guard
/// and each role's bottom-nav shell. Replace with a real credential form
/// once auth is implemented.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
=======
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
const _rememberedEmailKey = 'remembered_email';

/// Mirrors `src/pages/auth/Login.tsx`. Mock auth only: the listed demo
/// accounts (password 123456) sign in as Customer.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _rememberMe = false;
  bool _isSubmitting = false;
  bool _submitted = false;
  String? _formErrorKey;

  @override
  void initState() {
    super.initState();
    _loadRememberedEmail();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadRememberedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString(_rememberedEmailKey);
      if (email != null && email.isNotEmpty && mounted) {
        setState(() {
          _email.text = email;
          _rememberMe = true;
        });
      }
    } catch (_) {
      // Storage unavailable — remembering is best-effort.
    }
  }

  Future<void> _saveRememberedEmail(String? email) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (email != null) {
        await prefs.setString(_rememberedEmailKey, email);
      } else {
        await prefs.remove(_rememberedEmailKey);
      }
    } catch (_) {}
  }

  String? get _emailError => _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'validation.emailInvalid' : null;
  String? get _passwordError => _submitted && _password.text.isEmpty ? 'validation.passwordRequired' : null;

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _formErrorKey = null;
    });
    if (_emailError != null || _passwordError != null) return;

    final session = AuthScope.of(context);
    final router = GoRouter.of(context);
    setState(() => _isSubmitting = true);
    try {
      final user = await session.service.login(_email.text, _password.text);
      await _saveRememberedEmail(_rememberMe ? _email.text.trim() : null);
      session.signIn(user);
      router.go(RoutePaths.customerHome);
    } on AuthException catch (error) {
      if (mounted) setState(() => _formErrorKey = error.key);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
>>>>>>> Stashed changes
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);

    void signInAs(AppRole role, String home) {
      session.setRole(role);
      context.go(home);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.login_outlined, size: 40),
              const SizedBox(height: AppSpacing.md),
              Text('Chọn vai trò để tiếp tục', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Chưa có backend xác thực — đây là lối vào tạm thời để test điều hướng theo vai trò.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: 'Vào với vai trò Learner',
                onPressed: () => signInAs(AppRole.learner, RoutePaths.learnerHome),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Vào với vai trò Baker',
                variant: AppButtonVariant.secondary,
                onPressed: () => signInAs(AppRole.baker, RoutePaths.bakerDashboard),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
<<<<<<< Updated upstream
=======

class _MockAccounts extends StatelessWidget {
  const _MockAccounts({required this.onPick});

  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.muted.withValues(alpha: 0.6),
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('login.mockAccounts'), style: theme.labelMedium),
          const SizedBox(height: AppSpacing.xs),
          for (final account in MockAuthService.accounts)
            InkWell(
              onTap: () => onPick(account.email),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '${_accountLabel(account)}: ${account.email}',
                  style: theme.bodySmall?.copyWith(fontFamily: 'monospace'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _accountLabel(MockUser account) => 'Customer';
>>>>>>> Stashed changes
