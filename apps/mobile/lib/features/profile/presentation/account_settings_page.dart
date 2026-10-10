import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/services/firebase_status.dart';
import '../../help/presentation/help_page.dart';
import '../../legal/presentation/privacy_page.dart';
import '../../legal/presentation/terms_page.dart';
import 'edit_profile_page.dart';

/// Matches `ProfilePage` ("Account Settings"): the profile card with the
/// privacy reassurance, then the settings list beneath it.
class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthRepository().currentUser;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const PageBackButton(),
                  Expanded(
                    child: Center(
                      child: Text(
                        'Account Settings',
                        style: AppTypography.subheading,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              _ProfileCard(uid: user?.uid, fallbackName: user?.displayName),
              const SizedBox(height: AppSpacing.xl),
              _SettingsTile(
                label: 'Privacy',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const PrivacyPage())),
              ),
              _SettingsTile(
                label: 'Terms and Conditions',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const TermsPage())),
              ),
              _SettingsTile(
                label: 'Help & Guides',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const HelpPage())),
              ),
              _SettingsTile(
                label: 'Log Out',
                color: AppColors.error,
                onTap: () => AuthRepository().signOut(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.uid, required this.fallbackName});

  final String? uid;
  final String? fallbackName;

  @override
  Widget build(BuildContext context) {
    final id = uid;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.surfaceContainerHighest),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 44,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            child: Icon(
              Icons.person,
              size: 48,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lock_outline,
                size: 14,
                color: AppColors.secondary,
              ),
              const SizedBox(width: AppSpacing.xxs),
              // Flexible so the sentence wraps instead of overflowing the
              // card on a narrow phone.
              Flexible(
                child: Text(
                  'Only you and your doctor can see your information',
                  style: AppTypography.caption.copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (id == null)
            _ProfileDetails(name: fallbackName ?? 'Username')
          else if (!FirebaseStatus.isReady)
            _ProfileDetails(name: fallbackName ?? 'Username')
          else
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(id)
                  .snapshots(),
              builder: (context, snapshot) {
                final data = snapshot.data?.data();
                return _ProfileDetails(
                  name:
                      data?['displayName'] as String? ??
                      fallbackName ??
                      'Username',
                  age: data?['age']?.toString(),
                  address: data?['address'] as String?,
                );
              },
            ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: 180,
            child: PrimaryButton(
              label: 'Edit Profile',
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EditProfilePage()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileDetails extends StatelessWidget {
  const _ProfileDetails({required this.name, this.age, this.address});

  final String name;
  final String? age;
  final String? address;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(name, style: AppTypography.heading.copyWith(fontSize: 22)),
        const SizedBox(height: AppSpacing.xxs),
        Text(age ?? 'Age', style: AppTypography.caption),
        Text(address ?? 'Address', style: AppTypography.caption),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({required this.label, required this.onTap, this.color});

  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: AppColors.surfaceContainerHighest,
              width: 0.5,
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: AppTypography.body.copyWith(
                color: color ?? AppColors.onSurface,
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: color ?? AppColors.surfaceContainerHighest,
            ),
          ],
        ),
      ),
    );
  }
}
