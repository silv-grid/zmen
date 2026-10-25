import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/history/presentation/history_page.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/profile/presentation/edit_profile_page.dart';

import 'helpers/fake_app_services.dart';

DateTime _clock() => DateTime(2026, 10, 1, 9, 30);

HistoryEntry _entry(String id, DateTime at) => HistoryEntry(
  id: id,
  title: 'Assessment',
  result: 'Normal',
  resultBadge: 'low',
  sourceId: id,
  createdAt: at,
  phLevel: 7.4,
  spermConcentration: 42,
  viscosity: 55,
);

final _entries = [_entry('today', DateTime(2026, 10, 1, 9, 14))];

Finder _notice() => find.byKey(const Key('app-notice-error'));
Finder _retry() => find.widgetWithText(SnackBarAction, 'Retry');

const _slide = Duration(milliseconds: 400);

/// The notice is built a frame after the call, then slides in.
Future<void> _settleIn(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(_slide);
}

/// A tiny host with a button that raises a notice and a text field.
Widget _host(void Function(BuildContext) onShow) => MaterialApp(
  theme: AppTheme.light,
  home: Builder(
    builder: (context) => Scaffold(
      body: Column(
        children: [
          TextButton(onPressed: () => onShow(context), child: const Text('go')),
          const TextField(),
        ],
      ),
    ),
  ),
);

Future<void> _pumpHistory(
  WidgetTester tester,
  Stream<List<HistoryEntry>> Function() stream,
) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: Navigator(
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          builder: (_) => HistoryPage(
            historyStream: stream,
            fillMetrics: (e) async => e,
            clock: _clock,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _pumpHome(
  WidgetTester tester,
  Stream<List<HistoryEntry>> Function() stream,
) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: HomePage(
        historyStream: stream,
        fillMetrics: (e) async => e,
        userName: 'Username',
        clock: _clock,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  group('ELE-107 QA: dedup', () {
    testWidgets('a repeat of the showing message does not restart its timer', (
      tester,
    ) async {
      await tester.pumpWidget(_host((c) => showAppNotice(c, 'Offline.')));
      await tester.tap(find.text('go'));
      await _settleIn(tester);
      // 4 s into a 5 s notice a rebuild-driven repeat arrives.
      await tester.pump(const Duration(seconds: 4));
      await tester.tap(find.text('go'));
      await tester.pump();
      // 2 s later the original 5 s are over. A re-shown copy would still be up.
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Offline.'), findsNothing);
    });

    testWidgets('a repeat keeps the same SnackBar instead of a new one', (
      tester,
    ) async {
      await tester.pumpWidget(_host((c) => showAppNotice(c, 'Offline.')));
      await tester.tap(find.text('go'));
      await _settleIn(tester);
      final before = tester.widget<SnackBar>(find.byType(SnackBar));
      await tester.tap(find.text('go'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        identical(tester.widget<SnackBar>(find.byType(SnackBar)), before),
        isTrue,
      );
    });

    testWidgets('History: two errors in a row show one notice', (tester) async {
      final stream = StreamController<List<HistoryEntry>>();
      addTearDown(stream.close);
      await _pumpHistory(tester, () => stream.stream);
      stream.add(_entries);
      await tester.pump();
      await tester.pump();
      stream.addError(StateError('one'));
      await _settleIn(tester);
      stream.addError(StateError('two'));
      await _settleIn(tester);
      expect(find.text('Could not refresh your history.'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Thu, Oct 1'), findsOneWidget);
    });
  });

  group('ELE-107 QA: placement', () {
    testWidgets('stays above the keyboard and clear of the nav bar inset', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34, top: 24);
      tester.view.padding = const FakeViewPadding(top: 24);
      addTearDown(tester.view.resetViewInsets);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      await tester.pumpWidget(
        _host(
          (c) => showAppNotice(
            c,
            'Could not save your changes.',
            actionLabel: 'Retry',
            onAction: () {},
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.tap(find.text('go'));
      await _settleIn(tester);
      final box = tester.getRect(find.byType(SnackBar));
      expect(box.bottom, lessThanOrEqualTo(800 - 300));
      expect(box.top, greaterThanOrEqualTo(24));
      expect(tester.takeException(), isNull);
    });

    testWidgets('with the keyboard closed it clears the gesture-bar inset', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(393, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPadding);
      await tester.pumpWidget(_host((c) => showAppNotice(c, 'Offline.')));
      await tester.tap(find.text('go'));
      await _settleIn(tester);
      expect(
        tester.getRect(find.byType(SnackBar)).bottom,
        lessThanOrEqualTo(800 - 34),
      );
    });
  });

  group('ELE-107 QA: recovery and lifetime', () {
    testWidgets(
      'Edit Profile: dismissing the load notice keeps typed text and Save',
      (tester) async {
        var loads = 0;
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: fakeServicesBuilder,
            home: EditProfilePage(
              loadProfile: () async {
                loads++;
                if (loads == 1) throw StateError('offline');
                return const EditProfileData(name: 'Marcus', age: '35');
              },
              saveProfile: (_) async {},
            ),
          ),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(_notice(), findsOneWidget);
        // The user types, then dismisses the notice.
        await tester.enterText(
          find.descendant(
            of: find.byWidgetPredicate(
              (w) => w is AppInputField && w.label == 'Username',
            ),
            matching: find.byType(TextField),
          ),
          'Typed',
        );
        await tester.pump();
        await tester.pump(_slide);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(_notice(), findsNothing);
        expect(find.text('Typed'), findsOneWidget);
        // Save is still on the page after the dismissal.
        expect(find.text('Save Changes'), findsOneWidget);
      },
    );

    testWidgets('the notice is gone after the page is left', (tester) async {
      final navKey = GlobalKey<NavigatorState>();
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          navigatorKey: navKey,
          builder: fakeServicesBuilder,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EditProfilePage(
                      loadProfile: () async => throw StateError('offline'),
                      saveProfile: (_) async {},
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(_notice(), findsOneWidget);
      navKey.currentState!.pop();
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('open'), findsOneWidget);
      expect(_notice(), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
      'Home: closing the app with a refresh notice up does not throw',
      (tester) async {
        final stream = StreamController<List<HistoryEntry>>();
        addTearDown(stream.close);
        await _pumpHome(tester, () => stream.stream);
        stream.add(_entries);
        await tester.pump();
        await tester.pump();
        stream.addError(StateError('boom'));
        await _settleIn(tester);
        expect(_notice(), findsOneWidget);
        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('History: a fresh snapshot after a failure clears the notice', (
      tester,
    ) async {
      final stream = StreamController<List<HistoryEntry>>.broadcast();
      addTearDown(stream.close);
      await _pumpHistory(tester, () => stream.stream);
      stream.add(_entries);
      await tester.pump();
      await tester.pump();
      stream.addError(StateError('boom'));
      await _settleIn(tester);
      expect(_notice(), findsOneWidget);
      stream.add(_entries);
      await _settleIn(tester);
      await tester.pump();
      await tester.pump(_slide);
      expect(_notice(), findsNothing);
    });

    // FINDING (ELE-107): with data on screen, the refresh error has its Retry
    // only inside the notice. After the notice is dismissed or auto-hides
    // (8 s) there is no Retry or refresh anywhere on Home or History, so the
    // user keeps stale data and cannot recover without leaving the page. The
    // acceptance says recovery stays available after dismissal. Unskip when
    // the page offers a recovery (for example a Retry text button or
    // pull-to-refresh).
    for (final page in ['History', 'Home']) {
      testWidgets(
        '$page: Retry stays reachable after the refresh notice is dismissed',
        (tester) async {
          final stream = StreamController<List<HistoryEntry>>();
          addTearDown(stream.close);
          if (page == 'History') {
            await _pumpHistory(tester, () => stream.stream);
          } else {
            await _pumpHome(tester, () => stream.stream);
          }
          stream.add(_entries);
          await tester.pump();
          await tester.pump();
          stream.addError(StateError('boom'));
          await tester.pump();
          await tester.pump();
          await tester.pump(_slide);
          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
          expect(_notice(), findsNothing);
          if (page == 'History') {
            expect(find.text('Thu, Oct 1'), findsOneWidget);
          }
          expect(find.text('Could not load your history'), findsNothing);
          expect(find.text('Retry'), findsOneWidget);
        },
        skip: true,
      );
    }

    testWidgets('Retry action is hit-testable at 320 wide, scale 1.5', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showAppNotice(
                  context,
                  'Could not refresh your history.',
                  actionLabel: 'Retry',
                  onAction: () => taps++,
                ),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await _settleIn(tester);
      expect(tester.takeException(), isNull);
      await tester.tap(_retry());
      await tester.pump();
      expect(taps, 1);
    });
  });
}
