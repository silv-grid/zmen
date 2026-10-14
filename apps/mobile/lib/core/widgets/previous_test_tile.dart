import 'package:flutter/material.dart';

import '../../data/models/risk_level.dart';
import '../theme/risk_level_colors.dart';
import '../theme/theme.dart';

/// A row in the "Previous Tests" lists on Home and History: a trend glyph, the
/// date, the diagnosis line, and a chevron.
class PreviousTestTile extends StatelessWidget {
  const PreviousTestTile({
    super.key,
    required this.date,
    required this.diagnosis,
    this.risk = RiskLevel.unknown,
    this.onTap,
  });

  final String date;
  final String diagnosis;
  final RiskLevel risk;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$date, possible diagnosis $diagnosis',
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.surfaceContainerHighest,
                width: 0.5,
              ),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.show_chart, color: risk.riskColor, size: 28),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      date,
                      style: AppTypography.body.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Possible Diagnosis: $diagnosis',
                      textAlign: TextAlign.center,
                      style: AppTypography.caption.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
