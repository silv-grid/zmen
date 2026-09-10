import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Camera capture guide with corner brackets. Ported from `ScannerFrame.js`.
/// [imagePath] shows the captured photo once available; null shows the empty
/// guide.
class ScannerFrame extends StatelessWidget {
  const ScannerFrame({super.key, required this.label, this.imagePath});

  final String label;
  final String? imagePath;

  @override
  Widget build(BuildContext context) {
    final path = imagePath;

    return Container(
      height: 288,
      width: double.infinity,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: AppColors.secondary.withValues(alpha: 0.7)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (path != null)
            Positioned.fill(child: Image.file(File(path), fit: BoxFit.cover)),
          const Align(
            alignment: Alignment.topLeft,
            child: _CornerBracket(top: true, left: true),
          ),
          const Align(
            alignment: Alignment.topRight,
            child: _CornerBracket(top: true, left: false),
          ),
          const Align(
            alignment: Alignment.bottomLeft,
            child: _CornerBracket(top: false, left: true),
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: _CornerBracket(top: false, left: false),
          ),
          if (path == null)
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}

class _CornerBracket extends StatelessWidget {
  const _CornerBracket({required this.top, required this.left});

  final bool top;
  final bool left;

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: AppColors.primary, width: 4);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: SizedBox(
        width: 32,
        height: 32,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: top ? side : BorderSide.none,
              bottom: top ? BorderSide.none : side,
              left: left ? side : BorderSide.none,
              right: left ? BorderSide.none : side,
            ),
          ),
        ),
      ),
    );
  }
}
