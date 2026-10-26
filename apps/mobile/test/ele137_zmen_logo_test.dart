import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-137: the new ZMEN lockup, a painted mark tile beside an upright
/// "ZMEN" in Plus Jakarta Sans ExtraBold.
Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(393, 852),
  double scale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => fakeServicesBuilder(
        context,
        MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: page,
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('the word is upright ExtraBold Plus Jakarta Sans in primary', (
    tester,
  ) async {
    await _pump(tester, const Center(child: ZmenLogo(fontSize: 34)));

    final word = tester.widget<Text>(find.text('ZMEN'));
    expect(word.style!.fontFamily, AppTypography.headingFamily);
    expect(word.style!.fontWeight, FontWeight.w800);
    expect(word.style!.fontStyle, isNot(FontStyle.italic));
    expect(word.style!.color, AppColors.primary);
    expect(word.style!.decoration, isNot(TextDecoration.underline));
  });

  testWidgets('the mark tile sits beside the word, about the word size', (
    tester,
  ) async {
    await _pump(tester, const Center(child: ZmenLogo(fontSize: 34)));

    final mark = tester.getRect(find.byType(ZmenMark));
    final word = tester.getRect(find.text('ZMEN'));
    expect(mark.width, moreOrLessEquals(34 * 48 / 46, epsilon: 0.01));
    expect(mark.height, moreOrLessEquals(mark.width, epsilon: 0.01));
    expect(mark.right, lessThan(word.left));
    expect(mark.center.dy, moreOrLessEquals(word.center.dy, epsilon: 1));
    // No underline rule below the word any more.
    expect(
      find.descendant(
        of: find.byType(ZmenLogo),
        matching: find.byType(Container),
      ),
      findsNothing,
    );
  });

  testWidgets('the tile grows with the system text size', (tester) async {
    await _pump(
      tester,
      const Center(child: ZmenLogo(fontSize: 34)),
      scale: 1.5,
    );

    final mark = tester.getSize(find.byType(ZmenMark));
    expect(mark.width, moreOrLessEquals(51 * 48 / 46, epsilon: 0.01));
  });

  testWidgets('the logo reads as one "ZMEN" label', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const Center(child: ZmenLogo(fontSize: 34)));

    expect(find.bySemanticsLabel('ZMEN'), findsOneWidget);
    handle.dispose();
  });

  for (final (name, page) in [
    ('login', const LoginPage()),
    ('sign-up', const SignUpPage()),
  ]) {
    testWidgets('$name shows the lockup', (tester) async {
      await _pump(tester, page);
      expect(find.byType(ZmenLogo), findsOneWidget);
      expect(find.byType(ZmenMark), findsOneWidget);
    });

    for (final size in const [Size(393, 852), Size(320, 700)]) {
      for (final scale in const [1.0, 1.5, 2.0]) {
        testWidgets('$name logo fits at ${size.width.toInt()} x$scale', (
          tester,
        ) async {
          await _pump(tester, page, size: size, scale: scale);
          expect(tester.takeException(), isNull);
          final logo = tester.getRect(find.byType(ZmenLogo));
          expect(logo.left, greaterThanOrEqualTo(0));
          expect(logo.right, lessThanOrEqualTo(size.width));
        });
      }
    }
  }
}
