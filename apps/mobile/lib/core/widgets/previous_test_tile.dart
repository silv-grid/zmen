import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// A row in the "Previous Tests" lists on Home and History: a small trend
/// glyph, the date, the diagnosis line, and a chevron.
class PreviousTestTile extends StatelessWidget {
  const PreviousTestTile({
    super.key,
    required this.date,
    required this.diagnosis,
    this.onTap,
  });

  final String date;
  final String diagnosis;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.muted, width: 0.5)),
        ),
        child: Row(
          children: [
            const Icon(Icons.show_chart, color: AppColors.secondary, size: 28),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    date,
                    style: AppTypography.body.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Possible Diagnosis: $diagnosis',
                    style: AppTypography.caption.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.secondary),
          ],
        ),
      ),
    );
  }
}
