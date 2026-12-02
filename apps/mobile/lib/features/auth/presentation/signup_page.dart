import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/auth_repository.dart';

/// Matches `SignUpPage`: username, email, password, confirm password, then
/// Sign Up above an "already have an account" prompt and a Log In button.
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key, this.auth});

  /// Injected in tests; the app uses the default repository.
  final AuthRepository? auth;

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  late final _repo = widget.auth ?? AuthRepository();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _loading = false;

  /// Password checks are field validation: they show under their field once a
  /// sign-up has been attempted, and clear as the user fixes them.
  bool _attempted = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_password, _confirm]) {
      c.addListener(() {
        if (_attempted && mounted) setState(() {});
      });
    }
  }

  String? get _passwordError => _attempted && _password.text.length < 6
      ? 'Password must be at least 6 characters.'
      : null;

  String? get _confirmError => _attempted && _password.text != _confirm.text
      ? 'Passwords do not match.'
      : null;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    hideAppNotice(context);
    setState(() => _attempted = true);
    if (_passwordError != null || _confirmError != null) return;

    setState(() => _loading = true);
    try {
      await _repo.signUp(
        email: _email.text.trim(),
        password: _password.text,
        displayName: _username.text.trim(),
      );
      // AuthGate, the first route, now shows Verify Email under this page.
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      // A later step (name, email, profile write) failed after the account
      // was created: the account exists, so continue to Verify Email rather
      // than let a second tap fail with "email already in use".
      if (_repo.currentUser != null) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      showAppNotice(
        context,
        e is FirebaseAuthException && e.message != null
            ? e.message!
            : 'Sign up failed. Try again.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const ZmenLogo(fontSize: 34),
                const SizedBox(height: AppSpacing.xxl),
                AppInputField(
                  label: 'Username',
                  controller: _username,
                  placeholder: 'JDelaCruz',
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newUsername],
                  enabled: !_loading,
                ),
                AppInputField(
                  label: 'Email Address',
                  controller: _email,
                  placeholder: 'juandcruz@email.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !_loading,
                ),
                AppInputField(
                  controller: _password,
                  placeholder: 'Password',
                  errorText: _passwordError,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  enabled: !_loading,
                ),
                AppInputField(
                  controller: _confirm,
                  placeholder: 'Confirm Password',
                  errorText: _confirmError,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  enabled: !_loading,
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: AppSpacing.md),
                PrimaryButton(
                  label: 'Sign Up',
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: AppSpacing.md),
                Text('Already have an account?', style: AppTypography.caption),
                const SizedBox(height: AppSpacing.xs),
                PrimaryButton.outlined(
                  label: 'Log In',
                  onPressed: _loading
                      ? null
                      : () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
