import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/kit/presentation/buy_kit_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: HomePage(
        historyStream: () => Stream.value(const []),
        fillMetrics: (e) async => e,
        userName: 'Username',
        clock: () => DateTime(2026, 10, 1, 9),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  // ELE-126: the subtitle only shows when it fits; Ahem is too wide for that.
  setUpAll(loadBundledFonts);

  // ELE-101 supersedes ELE-94: the Home tile is disabled, so the Coming Soon
  // page is no longer reachable from Home.
  testWidgets('tapping Buy Testing Kit does nothing', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('Buy Testing Kit'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
    expect(find.text('Coming To You Soon'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('tapping the subtitle does nothing either', (tester) async {
    await _pumpHome(tester);
    await tester.tap(find.text('Coming soon'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
  });

  testWidgets('the tile is exposed as a disabled button', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpHome(tester);
    final data = tester
        .getSemantics(find.bySemanticsLabel(RegExp('Buy Testing Kit')))
        .getSemanticsData();
    expect(data.label, 'Buy Testing Kit, coming soon, disabled');
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('Test Now stays enabled', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpHome(tester);
    final data = tester
        .getSemantics(
          find
              .ancestor(
                of: find.text('Guided analysis'),
                matching: find.byType(Semantics),
              )
              .first,
        )
        .getSemanticsData();
    expect(data.flagsCollection.isEnabled, Tristate.isTrue);
    handle.dispose();
  });

  testWidgets('the title keeps its size at 393 and under large text', (
    tester,
  ) async {
    for (final scale in const [1.0, 1.5, 2.0]) {
      tester.view.physicalSize = const Size(393, 1500);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: fakeServicesBuilder(context, child),
          ),
          home: HomePage(
            historyStream: () => Stream.value(const []),
            fillMetrics: (e) async => e,
            userName: 'Username',
            clock: () => DateTime(2026, 10, 1, 9),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      final title = tester.getRect(find.text('Buy Testing Kit'));
      final tile = tester.getRect(
        find
            .ancestor(
              of: find.text('Buy Testing Kit'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(tester.takeException(), isNull, reason: 'scale $scale');
      // ELE-122: wraps instead of shrinking, so the size never drops. The
      // one-line check at 393 x1.0 is in ele122_action_tile_title_test.dart.
      expect(
        effectiveTextSize(
          tester,
          find.text('Buy Testing Kit'),
          baseSize: 15,
          scale: scale,
        ),
        greaterThanOrEqualTo(15 * scale - 0.01),
        reason: 'scale $scale',
      );
      expect(tile.contains(title.topLeft), isTrue);
      expect(tile.contains(title.bottomRight), isTrue);
    }
  });

  testWidgets('BuyKitPage Back to Home still works when reached directly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const BuyKitPage())),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Coming To You Soon'), findsOneWidget);
    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
  });
}
