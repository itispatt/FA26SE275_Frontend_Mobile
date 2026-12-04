import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/api/auth_exception.dart';
import '../../data/models/login_dto.dart';
import '../../../../shared/widgets/back_to.dart';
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
      _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'Vui lòng nhập địa chỉ email hợp lệ.' : null;
  String? get _passwordError => _submitted && _password.text.isEmpty ? 'Vui lòng nhập mật khẩu.' : null;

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
      if (mounted) setState(() => _formError = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reached with `go`, so there is no stack to pop.
    return BackTo(
      path: RoutePaths.guestHome,
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(title: 'Chào mừng trở lại', description: 'Đăng nhập vào tài khoản BakeAI của bạn.'),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Email',
              errorText: _emailError,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _password,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: 'Mật khẩu',
              errorText: _passwordError,
              suffixIcon: IconButton(
                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                tooltip: _showPassword ? 'Ẩn mật khẩu' : 'Hiện mật khẩu',
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            // Remember-me hugs the left edge, forgot-password the right.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(value: _rememberMe, onChanged: (v) => setState(() => _rememberMe = v ?? false)),
                    Flexible(
                      child: Text('Ghi nhớ đăng nhập', overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => context.go(RoutePaths.forgotPassword),
                child: Text('Quên mật khẩu?'),
              ),
            ],
          ),
          if (_formError != null) ...[
            Text(_formError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: _isSubmitting
                ? 'Đang đăng nhập…'
                : cooldownLabel('Đăng nhập'),
            isLoading: _isSubmitting,
            onPressed: _isSubmitting || isCoolingDown ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Chưa có tài khoản?'),
              TextButton(
                onPressed: () => context.go(RoutePaths.register),
                child: Text('Đăng ký'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
