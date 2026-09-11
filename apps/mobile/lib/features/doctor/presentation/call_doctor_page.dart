import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'find_hospital_page.dart';

/// Matches `CallDoctorPage`: the two distinct actions — call a doctor, or
/// find a hospital — above the disclaimer explaining why this exists at all.
class CallDoctorPage extends StatelessWidget {
  const CallDoctorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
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
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, color: AppColors.primary),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
              const SizedBox(height: AppSpacing.md),
              Center(
                child: Text('Call a Doctor', style: AppTypography.heading),
              ),
              const SizedBox(height: AppSpacing.xl),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  border: Border.all(color: AppColors.muted),
                ),
                child: Column(
                  children: [
                    const Text('👨‍⚕️', style: TextStyle(fontSize: 56)),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Even with great advancements in AI and technologies '
                      'like ZMEN, errors are still fairly common. We strongly '
                      'recommend consulting your results to a doctor to '
                      'ensure accuracy and ease of mind.',
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    PrimaryButton(
                      label: 'Call a Doctor',
                      onPressed: () => _showCallSheet(context),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    PrimaryButton(
                      label: 'Find a Hospital',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const FindHospitalPage(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const NoteCard(
                kind: NoteKind.caution,
                paragraphs: [
                  'The ZMEN Mobile App and Testing Kit are simply tools that '
                      'can help you make informed decisions for your prostate '
                      'health, and results should not be treated as '
                      'professional diagnosis. We recommend checking with a '
                      'doctor near you for professional help, and consult '
                      'with them about the results delivered by ZMEN.',
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// There is no doctor directory behind this app, so "Call a Doctor" offers
  /// the phone's own dialer rather than pretending to have a contact list.
  void _showCallSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusLg),
        ),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Call a urologist', style: AppTypography.subheading),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'ZMEN does not maintain its own doctor directory. Find a '
              'urologist near you, then call them from your phone.',
              style: AppTypography.caption,
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Find Urologists Nearby',
              onPressed: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const FindHospitalPage(),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Open Phone Dialer',
              variant: AppButtonVariant.ghost,
              onPressed: () => launchUrl(Uri.parse('tel:')),
            ),
          ],
        ),
      ),
    );
  }
}
