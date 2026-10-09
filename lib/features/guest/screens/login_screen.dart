import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/auth/mock_auth_service.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/constants/app_role.dart';
import '../../../core/routing/auth_scope.dart';
import '../../../core/routing/route_paths.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/auth_scaffold.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
const _rememberedEmailKey = 'remembered_email';

/// Mirrors `src/pages/auth/Login.tsx`. Mock auth only: the listed demo
/// accounts (password 123456) sign in as Customer.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
/// Mirrors `src/pages/auth/Login.tsx`.
///
/// No real auth backend is wired up yet, so this stub lets you pick which
/// role to sign in as — that's what exercises the role-based router guard
/// and each role's bottom-nav shell. Replace with a real credential form
/// once auth is implemented.
class LoginScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final session = AuthScope.of(context);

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

  String? get _emailError =>
      _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'validation.emailInvalid' : null;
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
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(title: context.tr('login.title'), description: context.tr('login.description')),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: context.tr('login.email'),
              errorText: _emailError != null ? context.tr(_emailError!) : null,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _password,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: context.tr('login.password'),
              errorText: _passwordError != null ? context.tr(_passwordError!) : null,
              suffixIcon: IconButton(
                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                tooltip: _showPassword ? context.tr('login.hidePassword') : context.tr('login.showPassword'),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(value: _rememberMe, onChanged: (v) => setState(() => _rememberMe = v ?? false)),
                  Text(context.tr('login.rememberMe')),
                ],
              ),
              TextButton(
                onPressed: () => context.go(RoutePaths.forgotPassword),
                child: Text(context.tr('login.forgotPassword')),
              ),
            ],
          ),
          if (_formErrorKey != null) ...[
            Text(context.tr(_formErrorKey!), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: _isSubmitting ? context.tr('login.submitting') : context.tr('login.submit'),
            isLoading: _isSubmitting,
            onPressed: _isSubmitting ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.md),
          _MockAccounts(
            onPick: (email) => setState(() {
              _email.text = email;
              _password.text = MockAuthService.mockPassword;
            }),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(context.tr('login.noAccount')),
              TextButton(
                onPressed: () => context.go(RoutePaths.register),
                child: Text(context.tr('login.signUp')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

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
