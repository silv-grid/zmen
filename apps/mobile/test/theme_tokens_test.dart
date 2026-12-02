import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';

/// Pins the theme to the sampled values in `docs/DESIGN.md` §1.
void main() {
  final theme = AppTheme.light;
  final scheme = theme.colorScheme;

  group('ColorScheme (DESIGN.md §1.1)', () {
    test('uses the sampled M3 roles exactly', () {
      expect(scheme.brightness, Brightness.light);
      expect(scheme.primary, const Color(0xFF005E55));
      expect(scheme.onPrimary, const Color(0xFFFFFFFF));
      expect(scheme.primaryContainer, const Color(0xFF9AF3E3));
      expect(scheme.onPrimaryContainer, const Color(0xFF005048));
      expect(scheme.surface, const Color(0xFFF9F9FF));
      expect(scheme.surfaceContainerLowest, const Color(0xFFFFFFFF));
      expect(scheme.surfaceContainerLow, const Color(0xFFF0F3FF));
      expect(scheme.surfaceContainer, const Color(0xFFE7EEFF));
      expect(scheme.surfaceContainerHigh, const Color(0xFFDEE8FF));
      expect(scheme.surfaceContainerHighest, const Color(0xFFD8E3FB));
      expect(scheme.onSurface, const Color(0xFF111C2D));
      expect(scheme.onSurfaceVariant, const Color(0xFF3E4947));
      expect(scheme.error, const Color(0xFFBA1A1A));
      expect(scheme.errorContainer, const Color(0xFFFFDAD6));
      expect(scheme.onErrorContainer, const Color(0xFF93000A));
      expect(scheme.tertiary, const Color(0xFF804400));
      expect(scheme.tertiaryContainer, const Color(0xFFFFDCC3));
      expect(scheme.secondary, const Color(0xFF3B4CD1));
      expect(scheme.secondaryContainer, const Color(0xFFEFF0FF));
    });

    test('page background is the surface role', () {
      expect(theme.scaffoldBackgroundColor, const Color(0xFFF9F9FF));
    });
  });

  group('ZmenColors extension (DESIGN.md §1.1 custom tokens)', () {
    final zmen = theme.extension<ZmenColors>()!;

    test('carries every custom token', () {
      expect(zmen.primaryAction, const Color(0xFF0E796D));
      expect(zmen.primarySoft, const Color(0xFFE6EFEE));
      expect(zmen.navInactive, const Color(0xFF586965));
      expect(zmen.errorSoft, const Color(0xFFFBECEF));
      expect(zmen.tertiaryContainerSoft, const Color(0xFFFFEADB));
      expect(zmen.chartPh, const Color(0xFF5B55DB));
      expect(zmen.chartOutlier, const Color(0xFFC25E25));
      expect(zmen.statusOk, const Color(0xFF059669));
      expect(zmen.statusOkContainer, const Color(0xFFECFDF5));
      expect(zmen.online, const Color(0xFF10B981));
      expect(zmen.calendarPast, const Color(0xFFFE4949));
    });

    test('copyWith replaces only the named token', () {
      final copy = zmen.copyWith(online: const Color(0xFF000000));
      expect(copy.online, const Color(0xFF000000));
      expect(copy.chartPh, zmen.chartPh);
    });

    test('lerp hits both endpoints', () {
      final other = zmen.copyWith(online: const Color(0xFF000000));
      expect(zmen.lerp(other, 0).online, zmen.online);
      expect(zmen.lerp(other, 1).online, const Color(0xFF000000));
    });

    testWidgets('context.zmen resolves from the theme', (tester) async {
      late ZmenColors seen;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              seen = context.zmen;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(seen.primaryAction, const Color(0xFF0E796D));
    });
  });

  group('Text styles (DESIGN.md §1.2)', () {
    void expectStyle(TextStyle? s, double size, FontWeight weight) {
      expect(s, isNotNull);
      expect(s!.fontSize, size);
      expect(s.fontWeight, weight);
    }

    test('text theme matches the scale', () {
      final t = theme.textTheme;
      expectStyle(t.displayLarge, 64, FontWeight.w800);
      expectStyle(t.headlineLarge, 26, FontWeight.w700);
      expectStyle(t.headlineMedium, 22, FontWeight.w600);
      expectStyle(t.titleLarge, 20, FontWeight.w600);
      expectStyle(t.titleMedium, 18, FontWeight.w600);
      expectStyle(t.bodyLarge, 15, FontWeight.w400);
      expectStyle(t.bodyMedium, 15, FontWeight.w400);
      expectStyle(t.labelLarge, 14, FontWeight.w600);
      expectStyle(t.bodySmall, 12, FontWeight.w400);
    });

    test('overline and metric styles', () {
      expectStyle(AppTypography.overline, 11, FontWeight.w700);
      expect(AppTypography.overline.letterSpacing, 0.5);
      expectStyle(AppTypography.metric, 40, FontWeight.w700);
    });

    test('headings use Plus Jakarta Sans, body uses Inter', () {
      expect(AppTypography.headingFamily, 'PlusJakartaSans');
      expect(AppTypography.bodyFamily, 'Inter');
      expect(theme.textTheme.headlineLarge!.fontFamily, 'PlusJakartaSans');
      expect(theme.textTheme.titleLarge!.fontFamily, 'PlusJakartaSans');
      expect(theme.textTheme.bodyMedium!.fontFamily, 'Inter');
      expect(theme.textTheme.labelLarge!.fontFamily, 'Inter');
    });
  });

  group('Spacing, radii, shadows (DESIGN.md §1.3)', () {
    test('tokens', () {
      expect(AppSpacing.pageGutter, 20);
      expect(AppSpacing.cardPadding, 16);
      expect(AppSpacing.cardGap, 16);
      expect(AppSpacing.sectionGap, 24);
      expect(AppSpacing.radiusCard, 24);
      expect(AppSpacing.radiusInner, 16);
    });

    test('card shadow is y4 blur16 of #111C2D at 5%', () {
      final s = AppShadows.card.single;
      expect(s.offset, const Offset(0, 4));
      expect(s.blurRadius, 16);
      expect(s.color, const Color(0xFF111C2D).withValues(alpha: 0.05));
    });

    test('theme wires card radius, pill buttons and app bar', () {
      final card = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(card.borderRadius, BorderRadius.circular(24));

      final shape = theme.filledButtonTheme.style!.shape!.resolve({})!;
      expect(shape, isA<StadiumBorder>());

      expect(theme.appBarTheme.centerTitle, isFalse);
      expect(theme.appBarTheme.backgroundColor, const Color(0xFFF9F9FF));
    });
  });

  group('Legacy aliases keep Backend code compiling', () {
    test('risk colours still resolve', () {
      expect(AppColors.riskLow, isA<Color>());
      expect(AppColors.riskHigh, isA<Color>());
      expect(AppColors.riskUnknown, isA<Color>());
    });
  });
}
