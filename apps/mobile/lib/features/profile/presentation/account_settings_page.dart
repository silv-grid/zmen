import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../core/router/main_shell.dart';
import '../../help/presentation/help_page.dart';
import '../../legal/presentation/privacy_terms_page.dart';
import 'edit_profile_page.dart';
import 'profile_avatar.dart';
import 'profile_summary.dart';

export 'profile_summary.dart' show profileInitials;

/// Matches `ui/main/Account Settings.png`: profile card, three grouped
/// sections, then Log Out. Photo (initials placeholder instead), Patient ID,
/// Verified Patient and the App
/// Settings section are left out because nothing backs them (DESIGN.md D5,
/// D6).
///
/// The PNG cards are nearly flat, so this screen overrides AppCard's default
/// shadow with a fainter one (AppCard itself is unchanged).
final _softShadow = <BoxShadow>[
  BoxShadow(
    color: const Color(0xFF111C2D).withValues(alpha: 0.03),
    offset: const Offset(0, 4),
    blurRadius: 16,
  ),
];

/// This page is the Settings tab root, so its back arrow only appears when it
/// has been pushed.
class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({
    super.key,
    this.auth,
    this.profileNameStream,
    this.profileStream,
  });

  final Stream<String?>? profileNameStream;

  /// Replaces the stored profile (name and avatar) in tests.
  final Stream<UserProfile?>? profileStream;

  /// Lets a test supply the signed-in user; defaults to the real repository.
  final AuthRepository? auth;

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // As the Settings tab root there is nothing to pop. Dropping the
      // leading slot keeps the title on the page gutter instead of behind an
      // empty 56 dp gap.
      appBar: AppTopBar(
        title: 'Account Settings',
        leading: Navigator.of(context).canPop()
            ? TopBarLeading.back
            : TopBarLeading.none,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.md,
            AppSpacing.pageGutter,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProfileCard(
                auth: auth,
                nameStream: profileNameStream,
                profileStream: profileStream,
                onEdit: () => _open(context, const EditProfilePage()),
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(label: 'Care & Services'),
              _SettingsGroup(
                children: [
                  SettingsRow(
                    icon: Icons.location_on_outlined,
                    title: 'Find a Hospital & Clinics',
                    subtitle: 'Search clinics and hospitals nearby',
                    onTap: () => MainShell.openCare(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(label: 'Resources & Support'),
              _SettingsGroup(
                children: [
                  SettingsRow(
                    icon: Icons.menu_book_outlined,
                    title: 'Help & Guides',
                    subtitle: 'Using your testing kit and the app',
                    onTap: () => _open(context, const HelpPage()),
                  ),
                  SettingsRow(
                    icon: Icons.science_outlined,
                    title: 'Testing Kit Instructions',
                    subtitle: 'Sample collection guidance',
                    tone: IconCircleTone.tertiarySoft,
                    onTap: () => _open(context, const HelpPage()),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(label: 'Legal & Security'),
              _SettingsGroup(
                children: [
                  SettingsRow(
                    icon: Icons.shield_outlined,
                    title: 'Privacy & Terms',
                    subtitle: 'Scan photos are analyzed, not stored',
                    tone: IconCircleTone.soft,
                    onTap: () => _open(context, const PrivacyTermsPage()),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              DangerTonalButton(
                label: 'Log Out',
                icon: Icons.logout,
                onPressed: () => (auth ?? AuthRepository()).signOut(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One white card holding a section's rows, separated by hairline dividers.
class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final divider = Divider(
      height: 1,
      indent: AppSpacing.md,
      endIndent: AppSpacing.md,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
    );

    return AppCard(
      shadows: _softShadow,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) divider,
            children[i],
          ],
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.auth,
    required this.nameStream,
    required this.profileStream,
    required this.onEdit,
  });

  final AuthRepository? auth;
  final Stream<String?>? nameStream;
  final Stream<UserProfile?>? profileStream;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return ProfileSummaryBuilder(
      auth: auth,
      nameStream: nameStream,
      profileStream: profileStream,
      builder: (context, summary) => ProfileCardContent(
        name: summary.name,
        email: summary.email,
        avatarId: summary.avatarId,
        onEdit: onEdit,
      ),
    );
  }
}

/// The profile card body: avatar placeholder, name and email, then Edit
/// Profile on the bottom row. Patient ID and Verified Patient are out of
/// scope (DESIGN.md D5), and there is no presence dot because the app has no
/// online status.
@visibleForTesting
class ProfileCardContent extends StatelessWidget {
  const ProfileCardContent({
    super.key,
    required this.name,
    required this.email,
    required this.onEdit,
    this.avatarId,
  });

  final String? name;
  final String? email;
  final String? avatarId;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final mail = blankToNull(email);
    final main = blankToNull(name) ?? mail;
    // With no username the email is already the main line.
    final sub = blankToNull(name) == null ? null : mail;

    return AppCard(
      shadows: _softShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProfileAvatar(
                initials: profileInitials(name, email),
                avatarId: avatarId,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (main != null)
                      Text(
                        main,
                        style: AppTypography.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (sub != null) ...[
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        sub,
                        style: AppTypography.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onEdit,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right, size: 18),
              label: const Text(
                'Edit Profile',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
