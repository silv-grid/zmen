import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'info_note.dart';

/// Superseded by [InfoNote]. Kept as a wrapper so the test-flow screens keep
/// compiling until they migrate. (Not annotated `@Deprecated` yet: that would
/// light up every call site in `flutter analyze`.)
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
    return InfoNote.custom(
      icon: kind == NoteKind.info
          ? Icons.help_outline
          : Icons.warning_amber_rounded,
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
              const SizedBox(height: AppSpacing.xs),
          ],
          if (linkLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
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
    );
  }
}
