import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// The ZMEN lockup (ELE-137): the mark tile beside an upright "ZMEN" in Plus
/// Jakarta Sans ExtraBold. Proportions follow row A of the logo concepts:
/// a 48 px tile with a 46 px word, 12 px radius and a 16 px gap.
class ZmenLogo extends StatelessWidget {
  const ZmenLogo({super.key, this.fontSize = 28});

  /// The word's size; the tile and gap scale with it.
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    // The tile follows the system text size so the lockup keeps its shape.
    final scaled = MediaQuery.textScalerOf(context).scale(fontSize);
    // Scales down rather than overflow on a narrow phone at a large text size.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ZmenMark(size: scaled * 48 / 46),
          SizedBox(width: scaled * 16 / 46),
          Text(
            'ZMEN',
            style: TextStyle(
              fontFamily: AppTypography.headingFamily,
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: fontSize * 2 / 46,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// The ZMEN mark tile on its own: a teal gradient square with a white "Z"
/// whose tail waves off to the right and a light teal head.
class ZmenMark extends StatelessWidget {
  const ZmenMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: const _ZmenMarkPainter(),
      ),
    );
  }
}

/// Draws `zmen-mark.svg` (a 108 unit viewBox) with the concepts' rounded
/// tile corners (12 of 48).
class _ZmenMarkPainter extends CustomPainter {
  const _ZmenMarkPainter();

  /// The gradient's light end; the dark end is `primary`.
  static const _gradientStart = Color(0xFF14907F);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size.width / 4)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_gradientStart, AppColors.primary],
        ).createShader(rect),
    );

    canvas.scale(size.width / 108);
    final z = Path()
      ..moveTo(40, 36)
      ..lineTo(70, 36)
      ..lineTo(38, 72)
      ..lineTo(60, 72)
      ..cubicTo(68, 72, 70, 64, 76, 64)
      ..cubicTo(81, 64, 82, 69, 86, 69);
    canvas.drawPath(
      z,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.onPrimary,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(33, 36), width: 20, height: 16),
      Paint()..color = AppColors.primaryContainer,
    );
  }

  @override
  bool shouldRepaint(_ZmenMarkPainter oldDelegate) => false;
}
