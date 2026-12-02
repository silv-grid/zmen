import 'package:flutter/painting.dart';

/// Spacing, radii and shadows (`docs/DESIGN.md` §1.3, est.).
abstract final class AppSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;

  // Named layout tokens.
  static const double pageGutter = 20;
  static const double cardPadding = 16;
  static const double cardGap = 16;
  static const double sectionGap = 24;

  // Radii. Buttons and chips are full pills: use `StadiumBorder`.
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 24;
  static const double radiusCard = 24;
  static const double radiusInner = 16;
}

abstract final class AppShadows {
  /// Very soft card shadow: y 4, blur 16, `#111C2D` at about 5%.
  static final card = <BoxShadow>[
    BoxShadow(
      color: const Color(0xFF111C2D).withValues(alpha: 0.05),
      offset: const Offset(0, 4),
      blurRadius: 16,
    ),
  ];
}
