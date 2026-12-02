import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/kit/presentation/buy_kit_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

Widget _app(Widget home, {double textScale = 1.0}) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: fakeServicesBuilder(context, child),
  ),
  home: home,
);

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    _app(
      HomePage(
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

/// ELE-101 disabled the Home tile, so the placeholder page is pushed directly.
/// The page itself (content, back paths, overflow) keeps its ELE-94 coverage.
Future<void> _openKit(WidgetTester tester) async {
  Navigator.of(
    tester.element(find.byType(HomePage)),
  ).push(MaterialPageRoute(builder: (_) => const BuyKitPage()));
  await tester.pumpAndSettle();
}

void main() {
  // Real fonts: under the default Ahem font the compact tile (ELE-126) has no
  // room for the "Coming soon" subtitle.
  setUpAll(loadBundledFonts);

  group('ELE-94 Buy Testing Kit placeholder', () {
    testWidgets('card says "Coming soon" and is not tappable', (tester) async {
      await _pumpHome(tester);
      expect(find.text('Coming soon'), findsOneWidget);
      await tester.tap(find.text('Coming soon'));
      await tester.pumpAndSettle();
      expect(find.byType(BuyKitPage), findsNothing);
    });

    testWidgets('no snackbar at any frame of the transition', (tester) async {
      await _pumpHome(tester);
      await tester.tap(find.text('Buy Testing Kit'));
      await tester.pump();
      expect(find.byType(SnackBar), findsNothing);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(SnackBar), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('not wired up yet'), findsNothing);
    });

    testWidgets('page content: title, icon, headline, button, no hard claims', (
      tester,
    ) async {
      await _pumpHome(tester);
      await _openKit(tester);
      final page = find.byType(BuyKitPage);
      expect(
        find.descendant(of: page, matching: find.text('Buy Testing Kit')),
        findsOneWidget,
      );
      expect(find.text('Coming To You Soon'), findsOneWidget);
      expect(
        find.descendant(
          of: page,
          matching: find.byIcon(Icons.shopping_bag_outlined),
        ),
        findsOneWidget,
      );
      expect(find.text('Back to Home'), findsOneWidget);
      final texts = tester
          .widgetList<Text>(
            find.descendant(of: page, matching: find.byType(Text)),
          )
          .map((t) => t.data ?? '')
          .join(' ');
      expect(
        texts,
        isNot(matches(RegExp(r'[0-9]'))),
        reason: 'no dates or prices',
      );
      expect(texts, isNot(contains(r'$')));
      expect(texts, isNot(contains('₱')));
      expect(texts.toLowerCase(), isNot(contains('partner')));
      expect(texts.toLowerCase(), isNot(contains('free')));
    });

    testWidgets('system back gesture returns to Home', (tester) async {
      await _pumpHome(tester);
      await _openKit(tester);
      expect(find.byType(BuyKitPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(BuyKitPage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('can be opened, closed and reopened', (tester) async {
      await _pumpHome(tester);
      for (var i = 0; i < 2; i++) {
        await _openKit(tester);
        expect(find.byType(BuyKitPage), findsOneWidget);
        await tester.tap(find.text('Back to Home'));
        await tester.pumpAndSettle();
        expect(find.byType(BuyKitPage), findsNothing);
      }
    });

    testWidgets('Back to Home does not crash as the only route', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(const BuyKitPage()));
      await tester.tap(find.text('Back to Home'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    for (final c in const [
      (393.0, 852.0, 1.0),
      (360.0, 800.0, 2.0),
      (360.0, 500.0, 2.0),
      (320.0, 480.0, 1.5),
    ]) {
      testWidgets('no overflow at ${c.$1}x${c.$2} scale ${c.$3}', (
        tester,
      ) async {
        tester.view.physicalSize = Size(c.$1, c.$2);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_app(const BuyKitPage(), textScale: c.$3));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        // Short viewport: the button must still be reachable by scrolling.
        await tester.ensureVisible(find.text('Back to Home'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Back to Home'), findsOneWidget);
      });
    }
  });
}
