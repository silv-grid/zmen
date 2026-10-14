import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Temporary placeholder for Home's "Buy Testing Kit" action until ordering
/// exists. No PNG: built from DESIGN.md tokens like Help and Terms.
class BuyKitPage extends StatelessWidget {
  const BuyKitPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const AppTopBar(title: 'Buy Testing Kit'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.pageGutter),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const IconCircle(
                  icon: Icons.shopping_bag_outlined,
                  tone: IconCircleTone.soft,
                  size: 96,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Coming To You Soon',
                  style: AppTypography.headingMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  "Ordering testing kits from the app isn't available yet. "
                  "We'll let you know here when it is.",
                  style: AppTypography.body.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xxl),
                PrimaryButton(
                  label: 'Back to Home',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
