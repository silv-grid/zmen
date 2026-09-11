import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// The ZMEN wordmark: italic navy capitals with a rule underneath, matching
/// the logo used across the FlutterFlow design.
class ZmenLogo extends StatelessWidget {
  const ZmenLogo({super.key, this.fontSize = 28});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'ZMEN',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
            letterSpacing: 1,
            color: AppColors.primary,
          ),
        ),
        Container(
          width: fontSize * 2.9,
          height: 2,
          color: AppColors.primary,
        ),
      ],
    );
  }
}
