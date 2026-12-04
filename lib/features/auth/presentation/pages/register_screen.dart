import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/routing/auth_scope.dart';
import '../../../../core/routing/route_paths.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../core/api/auth_exception.dart';
import '../../data/models/register_dto.dart';
import '../../../../shared/widgets/back_to.dart';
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

  String? get _nameError => _submitted && _name.text.trim().length < 2 ? 'Tên quá ngắn.' : null;
  String? get _emailError =>
      _submitted && !_emailPattern.hasMatch(_email.text.trim()) ? 'Vui lòng nhập địa chỉ email hợp lệ.' : null;
  String? get _passwordError => _submitted && (_password.text.length < 8 || _password.text.length > 72) ? 'Mật khẩu phải có từ 8 đến 72 ký tự.' : null;
  String? get _confirmError =>
      _submitted && _confirmPassword.text != _password.text ? 'Mật khẩu không khớp.' : null;
  String? get _termsError => _submitted && !_acceptTerms ? 'Bạn cần đồng ý với điều khoản để tiếp tục.' : null;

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
          _formError = error.message;
          _emailExists = error.code == 'EMAIL_ALREADY_EXISTS';
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Auth screens are reached with `go`, so there is no stack to pop.
    return BackTo(
      path: RoutePaths.login,
      child: _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(title: 'Tạo tài khoản', description: 'Tham gia BakeAI. Chúng tôi sẽ gửi mã qua email để xác minh địa chỉ của bạn.'),
          const SizedBox(height: AppSpacing.lg),
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: 'Họ và tên',
              hintText: 'Nguyễn Văn A',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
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
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _confirmPassword,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              labelText: 'Xác nhận mật khẩu',
              errorText: _confirmError,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Checkbox(value: _acceptTerms, onChanged: (v) => setState(() => _acceptTerms = v ?? false)),
              Expanded(child: Text('Tôi đồng ý với Điều khoản dịch vụ và Chính sách bảo mật')),
            ],
          ),
          if (_termsError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(_termsError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (_formError != null) ...[
            Text(_formError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (_emailExists) ...[
            // The account may exist but be unverified (the backend can't
            // re-register it), or the user may have forgotten they signed up.
            Text('Đã đăng ký trước đó nhưng chưa xác minh email?'),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                TextButton(
                  onPressed: () {
                    AuthScope.of(context).service.resumeRegistration(_email.text);
                    context.go(RoutePaths.verifyEmail);
                  },
                  child: Text('Xác minh email'),
                ),
                TextButton(
                  onPressed: () => context.go(RoutePaths.forgotPassword),
                  child: Text('Quên mật khẩu?'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: _isSubmitting
                ? 'Đang tạo tài khoản…'
                : cooldownLabel('Tạo tài khoản'),
            isLoading: _isSubmitting,
            onPressed: _isSubmitting || isCoolingDown ? null : _submit,
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Đã có tài khoản?'),
              TextButton(onPressed: () => context.go(RoutePaths.login), child: Text('Đăng nhập')),
            ],
          ),
        ],
      ),
    );
  }
}
