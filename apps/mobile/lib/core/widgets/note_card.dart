import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Tinted note used throughout the test flow. The FlutterFlow design uses two
/// variants: an informational one (question-mark icon) explaining the clinical
/// background of a phase, and a caution one (warning icon) carrying the
/// not-a-diagnosis disclaimer.
enum NoteKind { info, caution }

class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.paragraphs,
    this.kind = NoteKind.info,
    this.linkLabel,
    this.onLinkTap,
  });

  final List<String> paragraphs;
  final NoteKind kind;
  final String? linkLabel;
  final VoidCallback? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final icon = kind == NoteKind.info
        ? Icons.help_outline
        : Icons.warning_amber_rounded;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: AppColors.primary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final paragraph in paragraphs) ...[
                  Text(
                    '• $paragraph',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.onSurface,
                      height: 1.45,
                    ),
                  ),
                  if (paragraph != paragraphs.last)
                    const SizedBox(height: AppSpacing.sm),
                ],
                if (linkLabel != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  GestureDetector(
                    onTap: onLinkTap,
                    child: Text(
                      '• $linkLabel',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.primary,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
