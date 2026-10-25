import 'dart:io';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/kit/presentation/buy_kit_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/effective_text_size.dart';
import 'helpers/fake_app_services.dart';

/// ELE-101 QA: the Home "Buy Testing Kit" tile is disabled and BuyKitPage is
/// unreachable. Intentional deviation from ui/main/Home.png.
Future<void> _pump(
  WidgetTester tester, {
  double width = 393,
  double scale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1800);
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
        onOpenCare: () {},
        onOpenHistory: () {},
        onOpenSettings: () {},
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder get _tile => find
    .ancestor(of: find.text('Buy Testing Kit'), matching: find.byType(Material))
    .first;

void main() {
  // ELE-126: the subtitle only shows when it fits; Ahem is too wide for that.
  setUpAll(loadBundledFonts);

  testWidgets('grey fill, 38% foreground, "Coming soon", onTap null', (
    tester,
  ) async {
    await _pump(tester);
    final scheme = AppTheme.light.colorScheme;
    final material = tester.widget<Material>(_tile);
    expect(material.color, scheme.onSurface.withValues(alpha: 0.12));
    final title = tester.widget<Text>(find.text('Buy Testing Kit'));
    expect(title.style!.color, scheme.onSurface.withValues(alpha: 0.38));
    final sub = tester.widget<Text>(find.text('Coming soon'));
    expect(sub.style!.color, scheme.onSurface.withValues(alpha: 0.38));
    final icon = tester.widget<Icon>(
      find.descendant(of: _tile, matching: find.byType(Icon)),
    );
    expect(icon.color, scheme.onSurface.withValues(alpha: 0.38));
    final ink = tester.widget<InkWell>(
      find.descendant(of: _tile, matching: find.byType(InkWell)),
    );
    expect(ink.onTap, isNull);
    expect(find.text('Reorder kit • Soon'), findsNothing);
  });

  testWidgets('semantics: disabled button, no tap action, label as specified', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    final node = tester.getSemantics(
      find.bySemanticsLabel('Buy Testing Kit, coming soon, disabled'),
    );
    final data = node.getSemanticsData();
    expect(data.flagsCollection.isButton, isTrue);
    expect(data.flagsCollection.isEnabled, Tristate.isFalse);
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    expect(data.hasAction(SemanticsAction.focus), isFalse);
    // An accessibility service that fires tap anyway reaches nothing.
    tester.binding.rootPipelineOwner.semanticsOwner!.performAction(
      node.id,
      SemanticsAction.tap,
    );
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
    handle.dispose();
  });

  testWidgets('keyboard cannot focus or activate the tile', (tester) async {
    await _pump(tester);
    final tileFocus = find.descendant(of: _tile, matching: find.byType(Focus));
    for (final f in tester.widgetList<Focus>(tileFocus)) {
      expect(f.focusNode?.canRequestFocus ?? f.canRequestFocus, isFalse);
    }
    // Tab through the whole page and press Enter/Space on every stop: the
    // Buy page must never open.
    for (var i = 0; i < 12; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused != null) {
        expect(
          find.descendant(of: _tile, matching: find.byWidget(focused.widget)),
          findsNothing,
          reason: 'the disabled tile took focus on tab stop $i',
        );
      }
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
  });

  testWidgets('tap and long press do nothing (no route, no snackbar)', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(_tile, warnIfMissed: false);
    await tester.longPress(_tile, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  for (final width in const [393.0, 320.0]) {
    for (final scale in const [1.0, 1.5, 2.0]) {
      testWidgets('title fits the tile at full size, no overflow at $width '
          'wide, text $scale', (tester) async {
        await _pump(tester, width: width, scale: scale);
        expect(tester.takeException(), isNull);
        final title = tester.getRect(find.text('Buy Testing Kit'));
        final tile = tester.getRect(_tile);
        expect(tile.contains(title.topLeft), isTrue);
        expect(tile.contains(title.bottomRight), isTrue);
        // ELE-122: the title wraps instead of shrinking (no FittedBox), so it
        // never drops below its natural size. The one-line check at 393 x1.0
        // lives in ele122_action_tile_title_test.dart (bundled fonts; Ahem is
        // wider).
        expect(
          effectiveTextSize(
            tester,
            find.text('Buy Testing Kit'),
            baseSize: 15,
            scale: scale,
          ),
          greaterThanOrEqualTo(15 * scale - 0.01),
        );
        // The subtitle fits inside the tile as well (ELE-126: or is dropped).
        if (find.text('Coming soon').evaluate().isNotEmpty) {
          final sub = tester.getRect(find.text('Coming soon'));
          expect(tile.contains(sub.bottomRight), isTrue);
        }
      });
    }
  }

  testWidgets('the neighbouring tiles stay enabled', (tester) async {
    var care = 0;
    tester.view.physicalSize = const Size(393, 1800);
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
          onOpenCare: () => care++,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.textContaining('Consult'));
    await tester.pump();
    expect(care, 1);
  });

  test('BuyKitPage is unreachable: nothing in lib/ refers to it', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('buy_kit_page.dart')) continue;
      final text = f.readAsStringSync();
      if (text.contains('BuyKitPage') ||
          text.contains('buy_kit_page') ||
          text.contains('/buy')) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty);
  });
}
