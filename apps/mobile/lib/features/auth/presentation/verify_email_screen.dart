import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/auth_repository.dart';

/// Shown between sign-up and Home when `emailVerified` is false. Firestore
/// rules require `email_verified == true` before any assessment record can
/// be written, so this isn't cosmetic - unverified users genuinely can't use
/// the PRO flow yet.
///
/// There is no "I've verified" button: while the app is in the foreground
/// the screen reloads the user every [checkInterval], and once at once when
/// the app comes back (the user usually returns from their mail app).
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, this.auth, this.onVerified});

  /// Injected in tests; the app uses the default repository.
  final AuthRepository? auth;

  /// Called once when an automatic check finds the email verified.
  final VoidCallback? onVerified;

  static const checkInterval = Duration(seconds: 3);

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen>
    with WidgetsBindingObserver {
  late final _repo = widget.auth ?? AuthRepository();
  bool _sending = false;

  Timer? _timer;

  /// A check is in flight; ticks and resumes skip instead of overlapping.
  bool _checking = false;

  /// Verified; no more checks.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _check();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    if (_done) return;
    _timer = Timer.periodic(VerifyEmailScreen.checkInterval, (_) => _check());
  }

  /// Background checks are silent: a false result just waits for the next.
  Future<void> _check() async {
    if (_checking || _done) return;
    _checking = true;
    final verified = await _repo.reloadAndCheckVerified();
    _checking = false;
    if (!mounted || !verified) return;
    _done = true;
    _timer?.cancel();
    widget.onVerified?.call();
  }

  Future<void> _resend() async {
    hideAppNotice(context);
    setState(() => _sending = true);
    try {
      await _repo.resendVerificationEmail();
      if (mounted) {
        showAppNotice(
          context,
          'Verification email sent.',
          kind: AppNoticeKind.info,
        );
      }
    } catch (_) {
      // For example too-many-requests after a few taps.
      if (mounted) showAppNotice(context, 'Could not resend. Try again later.');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconCircle(
                icon: Icons.mark_email_unread_outlined,
                tone: IconCircleTone.primary,
                size: 56,
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Verify your email', style: AppTypography.heading),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'We sent a verification link to '
                '${_repo.currentUser?.email ?? 'your email'}. '
                'Open the link in that email. This page continues on its own.',
                style: AppTypography.body,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                      // A faint track so the ring reads at any frame.
                      backgroundColor: AppColors.primary.withValues(
                        alpha: 0.15,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'Waiting for verification',
                      style: AppTypography.caption,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton.outlined(
                label: 'Resend email',
                loading: _sending,
                onPressed: _resend,
              ),
              const SizedBox(height: AppSpacing.sm),
              PrimaryButton.outlined(
                label: 'Sign out',
                onPressed: () => _repo.signOut(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
