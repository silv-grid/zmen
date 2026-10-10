import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/test/presentation/ph_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/start_test_page.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(393, 852),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const StartTestPage())),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Finder get _readyButton =>
    find.widgetWithText(PrimaryButton, "I'm Ready to Start");

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('StartTestPage', () {
    testWidgets('shows the header, chip, title and subtitle', (tester) async {
      await _pump(tester);

      expect(find.widgetWithText(AppTopBar, 'Test'), findsOneWidget);
      expect(find.text('PRE-TEST PROTOCOL'), findsOneWidget);
      expect(find.text('Before You Begin'), findsOneWidget);
      expect(
        find.text(
          'Ensure accurate screening by reviewing these standard pre-test '
          'preparation steps.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('shows four reminder cards with their tag chips', (
      tester,
    ) async {
      await _pump(tester);

      const cards = {
        'Abstinence Window': 'Critical',
        'Clean Collection': 'Step 1',
        'Liquefaction Time': '15-30m',
        'Lighting & Environment': 'Optical',
      };
      expect(find.byType(AppCard), findsNWidgets(cards.length));
      for (final MapEntry(key: title, value: tag) in cards.entries) {
        final card = find.widgetWithText(AppCard, title);
        await _scrollTo(tester, card);
        expect(card, findsOneWidget, reason: title);
        expect(
          find.descendant(
            of: card,
            matching: find.widgetWithText(AppChip, tag),
          ),
          findsOneWidget,
          reason: '$title tag',
        );
        expect(
          find.descendant(of: card, matching: find.byType(IconCircle)),
          findsOneWidget,
          reason: '$title icon',
        );
      }
    });

    testWidgets('marks Critical with the critical chip tone', (tester) async {
      await _pump(tester);

      final chip = tester.widget<AppChip>(
        find.widgetWithText(AppChip, 'Critical'),
      );
      expect(chip.tone, ChipTone.critical);
    });

    testWidgets('keeps Ready disabled until the confirmation is checked', (
      tester,
    ) async {
      await _pump(tester);
      await _scrollTo(tester, _readyButton);

      expect(
        find.text(
          'I confirm I meet the abstinence period and have my kit ready.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<PrimaryButton>(_readyButton).onPressed, isNull);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      expect(tester.widget<PrimaryButton>(_readyButton).onPressed, isNotNull);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      expect(tester.widget<PrimaryButton>(_readyButton).onPressed, isNull);
    });

    testWidgets('tapping the confirmation text toggles the checkbox', (
      tester,
    ) async {
      await _pump(tester);
      final label = find.text(
        'I confirm I meet the abstinence period and have my kit ready.',
      );
      await _scrollTo(tester, label);

      await tester.tap(label);
      await tester.pumpAndSettle();

      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    });

    testWidgets('a disabled Ready button does not navigate', (tester) async {
      await _pump(tester);
      await _scrollTo(tester, _readyButton);

      await tester.tap(_readyButton, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.byType(PhTestPage), findsNothing);
      expect(find.byType(StartTestPage), findsOneWidget);
    });

    testWidgets('Ready navigates into PhTestPage once confirmed', (
      tester,
    ) async {
      await _pump(tester);
      await _scrollTo(tester, find.byType(Checkbox));

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await _scrollTo(tester, _readyButton);
      await tester.tap(_readyButton);
      await tester.pumpAndSettle();

      expect(find.byType(PhTestPage), findsOneWidget);
    });

    testWidgets('carries the not-a-diagnosis footer', (tester) async {
      await _pump(tester);
      final footer = find.text(
        'Screening support only. Not a medical diagnosis.',
      );
      await _scrollTo(tester, footer);

      expect(footer, findsOneWidget);
    });

    testWidgets('the back arrow pops to the previous page', (tester) async {
      await _pump(tester);

      await tester.tap(find.byType(PageBackButton));
      await tester.pumpAndSettle();

      expect(find.byType(StartTestPage), findsNothing);
    });

    testWidgets('does not overflow at 320 wide with 1.3x text', (tester) async {
      await _pump(tester, size: const Size(320, 640), textScale: 1.3);

      // Scrolling to the bottom walks the whole page; any RenderFlex overflow
      // is reported as a test exception.
      await _scrollTo(
        tester,
        find.text('Screening support only. Not a medical diagnosis.'),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('puts the arrow after the Ready label', (tester) async {
      await _pump(tester);
      await _scrollTo(tester, _readyButton);

      final label = tester.getCenter(find.text("I'm Ready to Start"));
      final arrow = tester.getCenter(
        find.descendant(
          of: _readyButton,
          matching: find.byIcon(Icons.arrow_forward),
        ),
      );
      expect(arrow.dx, greaterThan(label.dx));
    });
  });
}
