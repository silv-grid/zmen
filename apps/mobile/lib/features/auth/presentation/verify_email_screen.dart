import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/email_app_opener.dart';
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
///
/// Layout from `ui/others/Verify Email.png` (ELE-135), in the app's tokens.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({
    super.key,
    this.auth,
    this.onVerified,
    this.emailApp,
  });

  /// Injected in tests; the app uses the default repository.
  final AuthRepository? auth;

  /// Injected in tests; the app opens the email app through `MainActivity`.
  final EmailAppOpener? emailApp;

  /// Called once when an automatic check finds the email verified.
  final VoidCallback? onVerified;

  static const checkInterval = Duration(seconds: 3);

  /// Below this height the illustration and top gap shrink.
  static const _compactHeight = 720.0;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen>
    with WidgetsBindingObserver {
  late final _repo = widget.auth ?? AuthRepository();
  late final EmailAppOpener _emailApp =
      widget.emailApp ?? const MethodChannelEmailAppOpener();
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

  Future<void> _openEmailApp() async {
    hideAppNotice(context);
    bool opened;
    try {
      opened = await _emailApp.open();
    } catch (_) {
      opened = false;
    }
    if (!opened && mounted) {
      showAppNotice(
        context,
        'No email app found. Open your email in a browser.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        // Short screens (320x700 and the like) get a smaller circle and top
        // gap so everything fits at text scale 1.5 with the address shown.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact =
                constraints.maxHeight < VerifyEmailScreen._compactHeight;
            return _body(compact: compact);
          },
        ),
      ),
    );
  }

  Widget _body({required bool compact}) {
    // Scrolls on small phones at large text sizes; otherwise the Sign out
    // line sits at the bottom.
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.pageGutter,
              compact ? AppSpacing.xl : 68,
              AppSpacing.pageGutter,
              AppSpacing.xs,
            ),
            child: Column(
              children: [
                _MailIllustration(
                  key: const Key('verify-email-illustration'),
                  size: compact ? 104 : 128,
                ),
                SizedBox(height: compact ? AppSpacing.xl : AppSpacing.xxl),
                Text(
                  'Verify your email',
                  style: AppTypography.heading,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Open the link in the email we sent to '
                  '${_repo.currentUser?.email ?? 'you'}. '
                  'This page continues on its own.',
                  style: AppTypography.body.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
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
                const SizedBox(height: AppSpacing.xl),
                PrimaryButton(
                  label: 'Open my email app',
                  tone: PrimaryButtonTone.action,
                  onPressed: _openEmailApp,
                ),
                const SizedBox(height: AppSpacing.xs),
                _TextAction(
                  label: 'Resend email',
                  loading: _sending,
                  onPressed: _resend,
                ),
                const Spacer(),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Use a different email?',
                      style: AppTypography.caption,
                    ),
                    _TextAction(
                      label: 'Sign out',
                      small: true,
                      onPressed: () => _repo.signOut(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A large soft circle with an envelope and a red "1" badge, like the
/// reference; decorative, so it reads as one label.
class _MailIllustration extends StatelessWidget {
  const _MailIllustration({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Email sent',
      image: true,
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            color: AppColors.primarySoft,
            shape: BoxShape.circle,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.mail_rounded,
                size: size * 0.66,
                color: AppColors.primaryAction.withValues(alpha: 0.55),
              ),
              Transform.translate(
                // The envelope's top-right corner.
                offset: Offset(size * 0.26, -size * 0.2),
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.calendarPast,
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    '1',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontFamily: AppTypography.bodyFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 1,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A primary-colour text button with a 48 px tap area. While [loading] it
/// shows a spinner and is announced as "<label>, loading" (ELE-93).
class _TextAction extends StatelessWidget {
  const _TextAction({
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.small = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool loading;

  /// Caption-sized, for the quiet Sign out link.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final style = (small ? AppTypography.caption : AppTypography.button)
        .copyWith(color: AppColors.primary, fontWeight: FontWeight.w600);
    return TextButton(
      onPressed: loading ? null : onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      child: loading
          ? Semantics(
              label: '$label, loading',
              child: const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primary,
                ),
              ),
            )
          : Text(label, style: style, textAlign: TextAlign.center),
    );
  }
}
