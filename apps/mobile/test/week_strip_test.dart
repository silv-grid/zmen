import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/home/presentation/week_strip.dart';

/// Thursday 8 October 2026. The current week is Oct 4-10, the one before it
/// Sep 27 - Oct 3 (it crosses a month), then Sep 20-26 and Sep 13-19.
final _today = DateTime(2026, 10, 8, 9);

Future<void> _pump(WidgetTester tester, Set<DateTime> testDays) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.pageGutter),
          child: WeekStrip(today: _today, testDays: testDays),
        ),
      ),
    ),
  );
}

Future<void> _swipeToEarlier(WidgetTester tester) async {
  await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
  await tester.pumpAndSettle();
}

Future<void> _swipeToLater(WidgetTester tester) async {
  await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
  await tester.pumpAndSettle();
}

Color? _circleColor(WidgetTester tester, String key) {
  final box = tester.widget<Container>(find.byKey(Key(key)));
  return (box.decoration as BoxDecoration?)?.color;
}

void main() {
  final testDays = {DateTime(2026, 9, 29), DateTime(2026, 9, 14)};

  testWidgets('starts on the current week with today in the label', (
    tester,
  ) async {
    await _pump(tester, testDays);
    expect(find.text('October 8'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.byKey(const Key('day-2026-10-04')), findsOneWidget);
  });

  testWidgets('swiping right shows the previous week and its label', (
    tester,
  ) async {
    await _pump(tester, testDays);
    await _swipeToEarlier(tester);
    expect(find.byKey(const Key('day-2026-09-27')), findsOneWidget);
    expect(find.byKey(const Key('day-2026-10-03')), findsOneWidget);
    expect(find.byKey(const Key('day-2026-10-04')), findsNothing);
    expect(find.text('Sep 27 - Oct 3'), findsOneWidget);
    expect(find.text('October 8'), findsNothing);
    expect(find.text('TODAY'), findsNothing);
  });

  testWidgets('a past test day is marked on an older week', (tester) async {
    await _pump(tester, testDays);
    await _swipeToEarlier(tester);
    final zmen = AppTheme.light.extension<ZmenColors>()!;
    expect(_circleColor(tester, 'day-2026-09-29'), zmen.calendarPast);
    expect(_circleColor(tester, 'day-2026-09-30'), isNull);
  });

  testWidgets('a same-month week reads "Sep 13 - 19"', (tester) async {
    await _pump(tester, testDays);
    for (var i = 0; i < 3; i++) {
      await _swipeToEarlier(tester);
    }
    expect(find.text('Sep 13 - 19'), findsOneWidget);
  });

  testWidgets('stops at the week of the oldest test day', (tester) async {
    await _pump(tester, testDays);
    for (var i = 0; i < 6; i++) {
      await _swipeToEarlier(tester);
    }
    expect(find.text('Sep 13 - 19'), findsOneWidget);
    expect(find.byKey(const Key('day-2026-09-14')), findsOneWidget);
  });

  testWidgets('cannot swipe past the current week', (tester) async {
    await _pump(tester, testDays);
    await _swipeToLater(tester);
    expect(find.text('October 8'), findsOneWidget);
    expect(find.byKey(const Key('day-2026-10-04')), findsOneWidget);
    // And back again after visiting an older week.
    await _swipeToEarlier(tester);
    await _swipeToLater(tester);
    await _swipeToLater(tester);
    expect(find.text('October 8'), findsOneWidget);
  });

  testWidgets('without history there is no earlier week', (tester) async {
    await _pump(tester, {});
    await _swipeToEarlier(tester);
    expect(find.text('October 8'), findsOneWidget);
    expect(find.byKey(const Key('day-2026-10-04')), findsOneWidget);
  });

  testWidgets('today keeps its fill and TODAY marker in the current week', (
    tester,
  ) async {
    await _pump(tester, {DateTime(2026, 10, 8)});
    expect(_circleColor(tester, 'day-2026-10-08'), AppColors.primaryAction);
    expect(find.text('TODAY'), findsOneWidget);
  });

  group('semantics', () {
    testWidgets('names the week and counts its test days', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, testDays);
      expect(find.bySemanticsLabel('This week'), findsOneWidget);
      await _swipeToEarlier(tester);
      expect(
        find.bySemanticsLabel('Week of September 27, 1 test day'),
        findsOneWidget,
      );
      await _swipeToEarlier(tester);
      expect(
        find.bySemanticsLabel('Week of September 20, no test days'),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('scroll actions move between weeks within the bounds', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, testDays);
      final strip = find.bySemanticsLabel('This week');

      // On the current week there is nothing later to scroll to.
      var data = tester.getSemantics(strip).getSemanticsData();
      expect(data.hasAction(SemanticsAction.scrollLeft), isFalse);
      expect(data.hasAction(SemanticsAction.scrollRight), isTrue);

      tester.semantics.scrollRight(
        scrollable: find.semantics.byLabel('This week'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sep 27 - Oct 3'), findsOneWidget);

      tester.semantics.scrollLeft(
        scrollable: find.semantics.byLabel(RegExp('^Week of September 27')),
      );
      await tester.pumpAndSettle();
      expect(find.text('October 8'), findsOneWidget);
      handle.dispose();
    });
  });
}
