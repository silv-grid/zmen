import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../account/presentation/account_screen.dart';
import '../../legal/presentation/privacy_policy_screen.dart';

/// Settings tab: account, privacy policy, sign-out. Mirrors the legacy
/// Profile tab's role as the entry point to account-adjacent screens
/// (docs/USER_FLOWS.md).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          _Tile(
            icon: Icons.person_outline,
            title: 'Account',
            subtitle: user?.email,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AccountScreen()),
            ),
          ),
          _Tile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy Policy',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
            ),
          ),
          const Divider(height: AppSpacing.xl),
          _Tile(
            icon: Icons.logout,
            title: 'Sign out',
            titleColor: AppColors.danger,
            onTap: () => AuthRepository().signOut(),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: titleColor ?? AppColors.text),
      title: Text(
        title,
        style: AppTypography.body.copyWith(color: titleColor ?? AppColors.text),
      ),
      subtitle: subtitle == null ? null : Text(subtitle!, style: AppTypography.caption),
      trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
      onTap: onTap,
    );
  }
}
