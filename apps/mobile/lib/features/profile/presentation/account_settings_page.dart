import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/firebase_status.dart';
import '../../doctor/presentation/call_doctor_page.dart';
import '../../doctor/presentation/find_hospital_page.dart';
import '../../help/presentation/help_page.dart';
import '../../legal/presentation/privacy_terms_page.dart';
import 'edit_profile_page.dart';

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
  const AccountSettingsPage({super.key, this.auth});

  /// Lets a test supply the signed-in user; defaults to the real repository.
  final AuthRepository? auth;

  void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final user = (auth ?? AuthRepository()).currentUser;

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
                uid: user?.uid,
                fallbackName: user?.displayName,
                email: user?.email,
                onEdit: () => _open(context, const EditProfilePage()),
              ),
              const SizedBox(height: AppSpacing.lg),
              const SectionHeader(label: 'Care & Services'),
              _SettingsGroup(
                children: [
                  SettingsRow(
                    icon: Icons.phone_outlined,
                    title: 'Call a Doctor',
                    subtitle: 'Call a doctor or find a urologist near you',
                    tone: IconCircleTone.soft,
                    onTap: () => _open(context, const CallDoctorPage()),
                  ),
                  SettingsRow(
                    icon: Icons.location_on_outlined,
                    title: 'Find a Hospital & Clinics',
                    subtitle: 'Search clinics and hospitals nearby',
                    onTap: () => _open(context, const FindHospitalPage()),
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

/// Up to two upper-case letters from the username, else the email's first
/// letter, else null (the avatar then shows a person icon).
@visibleForTesting
String? profileInitials(String? name, String? email) {
  final words = (name ?? '')
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty);
  if (words.isNotEmpty) {
    return words.take(2).map(_firstChar).join().toUpperCase();
  }
  final mail = (email ?? '').trim();
  return mail.isEmpty ? null : _firstChar(mail).toUpperCase();
}

/// The first code point, so an emoji's surrogate pair is never split.
String _firstChar(String s) => String.fromCharCode(s.runes.first);

String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s;

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.uid,
    required this.fallbackName,
    required this.email,
    required this.onEdit,
  });

  final String? uid;
  final String? fallbackName;
  final String? email;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final id = uid;
    if (id == null || !FirebaseStatus.isReady) {
      return ProfileCardContent(
        name: _blankToNull(fallbackName),
        email: email,
        onEdit: onEdit,
      );
    }
    // While the profile loads, or if it fails, the signed-in account's own
    // name and email are shown, so the card never flashes a placeholder.
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(id)
          .snapshots(),
      builder: (context, snapshot) => ProfileCardContent(
        name:
            _blankToNull(snapshot.data?.data()?['displayName'] as String?) ??
            _blankToNull(fallbackName),
        email: email,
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
  });

  final String? name;
  final String? email;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final mail = _blankToNull(email);
    final main = _blankToNull(name) ?? mail;
    // With no username the email is already the main line.
    final sub = _blankToNull(name) == null ? null : mail;

    return AppCard(
      shadows: _softShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _AvatarPlaceholder(initials: profileInitials(name, email)),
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

class _AvatarPlaceholder extends StatelessWidget {
  const _AvatarPlaceholder({required this.initials});

  final String? initials;

  static const double size = 60;

  @override
  Widget build(BuildContext context) {
    const color = AppColors.onSurface;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.zmen.primarySoft,
        shape: BoxShape.circle,
      ),
      child: initials == null
          ? const Icon(Icons.person_outline, size: 28, color: color)
          : Text(
              initials!,
              style: AppTypography.titleSmall.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
    );
  }
}
