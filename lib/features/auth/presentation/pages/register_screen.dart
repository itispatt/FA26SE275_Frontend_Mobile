import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/l10n/locale_controller.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/api/auth_exception.dart';
import '../../data/models/register_dto.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/rate_limit_cooldown.dart';

/// Mirrors `src/pages/auth/Register.tsx`. Public sign-up on mobile creates a
/// Customer account: details -> email OTP (`/verify-email`) -> Customer home.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> with RateLimitCooldown {
  final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _showPassword = false;
  bool _acceptTerms = false;
  bool _isSubmitting = false;
  bool _submitted = false;
  String? _formError;
  bool _emailExists = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  String? get _nameError => _submitted && _name.text.trim().length < 2 ? 'validation.nameTooShort' : null;
  String? get _emailError =>
      _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'validation.emailInvalid' : null;
  String? get _passwordError => _submitted && (_password.text.length < 8 || _password.text.length > 72) ? 'validation.passwordLength' : null;
  String? get _confirmError =>
      _submitted && _confirmPassword.text != _password.text ? 'validation.passwordMismatch' : null;
  String? get _termsError => _submitted && !_acceptTerms ? 'validation.termsRequired' : null;

  Future<void> _submit() async {
    setState(() {
      _submitted = true;
      _formError = null;
      _emailExists = false;
    });
    if (_nameError != null || _emailError != null || _passwordError != null || _confirmError != null || _termsError != null) {
      return;
    }

    final session = AuthScope.of(context);
    final router = GoRouter.of(context);
    setState(() => _isSubmitting = true);
    try {
      await session.service.register(
        RegisterDTO(name: _name.text.trim(), email: _email.text.trim(), password: _password.text),
      );
      router.go(RoutePaths.verifyEmail);
    } on AuthException catch (error) {
      startCooldownFrom(error);
      if (mounted) {
        setState(() {
          _formError = error.describe(context);
          _emailExists = error.code == 'EMAIL_ALREADY_EXISTS';
        });
      }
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
          AuthHeader(title: context.tr('register.title'), description: context.tr('register.description')),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: context.tr('register.name'),
              hintText: context.tr('register.namePlaceholder'),
              errorText: _nameError != null ? context.tr(_nameError!) : null,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: context.tr('register.email'),
              errorText: _emailError != null ? context.tr(_emailError!) : null,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _password,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: context.tr('register.password'),
              errorText: _passwordError != null ? context.tr(_passwordError!) : null,
              suffixIcon: IconButton(
                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _confirmPassword,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: context.tr('register.confirmPassword'),
              errorText: _confirmError != null ? context.tr(_confirmError!) : null,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Checkbox(value: _acceptTerms, onChanged: (v) => setState(() => _acceptTerms = v ?? false)),
              Expanded(child: Text(context.tr('register.terms'))),
            ],
          ),
          if (_termsError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(context.tr(_termsError!), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (_formError != null) ...[
            Text(_formError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (_emailExists) ...[
            // The account may exist but be unverified (the backend can't
            // re-register it), or the user may have forgotten they signed up.
            Text(context.tr('register.emailExistsHint')),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  onPressed: () {
                    AuthScope.of(context).service.resumeRegistration(_email.text);
                    context.go(RoutePaths.verifyEmail);
                  },
                  child: Text(context.tr('register.verifyEmail')),
                ),
                TextButton(
                  onPressed: () => context.go(RoutePaths.forgotPassword),
                  child: Text(context.tr('login.forgotPassword')),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: _isSubmitting
                ? context.tr('register.submitting')
                : cooldownLabel(context, context.tr('register.submit')),
            isLoading: _isSubmitting,
            onPressed: _isSubmitting || isCoolingDown ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(context.tr('register.haveAccount')),
              TextButton(onPressed: () => context.go(RoutePaths.login), child: Text(context.tr('register.logIn'))),
            ],
          ),
        ],
      ),
    );
  }
}
