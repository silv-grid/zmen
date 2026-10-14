import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/auth_repository.dart';

/// Shown between sign-up and Home when `emailVerified` is false. Firestore
/// rules require `email_verified == true` before any assessment record can
/// be written, so this isn't cosmetic — unverified users genuinely can't use
/// the PRO flow yet.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _repo = AuthRepository();
  bool _sending = false;
  bool _checking = false;
  String? _message;
  bool _messageIsError = false;

  Future<void> _resend() async {
    setState(() {
      _sending = true;
      _message = null;
      _messageIsError = false;
    });
    await _repo.resendVerificationEmail();
    if (mounted) {
      setState(() {
        _sending = false;
        _message = 'Verification email sent.';
        _messageIsError = false;
      });
    }
  }

  Future<void> _iveVerified() async {
    setState(() => _checking = true);
    await _repo.currentUser?.reload();
    // AuthGate re-checks emailVerified on its own stream; nothing else to do
    // here besides give the user a moment of feedback if it hasn't landed yet.
    if (mounted) {
      setState(() {
        _checking = false;
        _message = _repo.currentUser?.emailVerified == true
            ? null
            : "Not verified yet — check your inbox.";
        _messageIsError = _message != null;
      });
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
                'Open it, then come back here.',
                style: AppTypography.body,
              ),
              if (_message != null) ...[
                const SizedBox(height: AppSpacing.md),
                if (_messageIsError)
                  InfoNote.error(text: _message!)
                else
                  Semantics(liveRegion: true, child: InfoNote(text: _message!)),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: "I've verified",
                loading: _checking,
                onPressed: _iveVerified,
              ),
              const SizedBox(height: AppSpacing.sm),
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
