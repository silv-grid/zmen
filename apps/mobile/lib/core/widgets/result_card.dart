import 'package:flutter/material.dart';

import '../../data/models/risk_level.dart';
import '../theme/theme.dart';
import 'app_card.dart';
import 'primary_button.dart';

/// Ported from `ResultCard.js`.
class ResultCard extends StatelessWidget {
  const ResultCard({
    super.key,
    required this.title,
    required this.scoreLabel,
    required this.risk,
    required this.summary,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String title;
  final String scoreLabel;
  final RiskLevel risk;
  final String summary;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTypography.heading),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: risk.color.withValues(alpha: 0.12),
              border: Border.all(color: risk.color),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${risk.label.toUpperCase()} RISK',
              style: AppTypography.caption.copyWith(
                color: risk.color,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            scoreLabel,
            style: AppTypography.display.copyWith(
              fontSize: 36,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(summary, style: AppTypography.body),
          const SizedBox(height: AppSpacing.lg),
          if (primaryActionLabel != null)
            PrimaryButton(
              label: primaryActionLabel!,
              onPressed: onPrimaryAction,
            ),
          if (secondaryActionLabel != null) ...[
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: secondaryActionLabel!,
              variant: AppButtonVariant.ghost,
              onPressed: onSecondaryAction,
            ),
          ],
        ],
      ),
    );
  }
}
