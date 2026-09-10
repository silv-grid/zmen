import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../doctors/presentation/nearby_doctors_screen.dart';
import '../../pro/presentation/ph_strip_scan_screen.dart';

/// Landing tab. Entry points into the one screening flow and the doctor
/// finder (docs/USER_FLOWS.md).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final name = FirebaseAuth.instance.currentUser?.displayName;

    return Scaffold(
      appBar: AppBar(title: const Text('ZMEN')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name == null || name.isEmpty ? 'Welcome' : 'Welcome, $name',
              style: AppTypography.heading,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Screening support only. Not a diagnosis.',
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              elevated: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ZMEN PRO', style: AppTypography.subheading),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'pH strip scan, semen scan, and viscosity input feed a '
                    'risk classification for reproductive health.',
                    style: AppTypography.body,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: 'Start PRO Screening',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PhStripScanScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Find care nearby', style: AppTypography.subheading),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    'Locate urologists and hospitals near you using your '
                    'device location.',
                    style: AppTypography.body,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: 'Find Nearby Doctors',
                    variant: AppButtonVariant.secondary,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NearbyDoctorsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
