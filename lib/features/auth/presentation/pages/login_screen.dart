import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/l10n/locale_controller.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/api/auth_exception.dart';
import '../../data/models/login_dto.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/rate_limit_cooldown.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
const _rememberedEmailKey = 'remembered_email';

/// Mirrors `src/pages/auth/Login.tsx`.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with RateLimitCooldown {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _rememberMe = false;
  bool _isSubmitting = false;
  bool _submitted = false;
  String? _formError;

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

  String? get _emailError =>
      _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'validation.emailInvalid' : null;
  String? get _passwordError => _submitted && _password.text.isEmpty ? 'validation.passwordRequired' : null;

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _formError = null;
    });
    if (_emailError != null || _passwordError != null) return;

    final session = AuthScope.of(context);
    final router = GoRouter.of(context);
    setState(() => _isSubmitting = true);
    try {
      final user = await session.service.login(LoginDTO(email: _email.text, password: _password.text));
      await _saveRememberedEmail(_rememberMe ? _email.text.trim() : null);
      // signIn also decides whether profile completion is needed; the router
      // redirects there from customer home if so.
      await session.signIn(user);
      router.go(RoutePaths.customerHome);
    } on AuthException catch (error) {
      if (error.code == 'EMAIL_NOT_VERIFIED') {
        // Password was correct but the email was never verified (e.g. the
        // user closed the app mid sign-up): continue verification instead.
        session.service.resumeRegistration(_email.text);
        router.go(RoutePaths.verifyEmail);
        return;
      }
      startCooldownFrom(error);
      if (mounted) setState(() => _formError = error.describe(context));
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
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(value: _rememberMe, onChanged: (v) => setState(() => _rememberMe = v ?? false)),
                    Flexible(
                      child: Text(context.tr('login.rememberMe'), overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.go(RoutePaths.forgotPassword),
                child: Text(context.tr('login.forgotPassword')),
              ),
            ],
          ),
          if (_formError != null) ...[
            Text(_formError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: _isSubmitting
                ? context.tr('login.submitting')
                : cooldownLabel(context, context.tr('login.submit')),
            isLoading: _isSubmitting,
            onPressed: _isSubmitting || isCoolingDown ? null : _submit,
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
