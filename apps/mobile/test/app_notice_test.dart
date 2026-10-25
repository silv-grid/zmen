import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

/// Shows [messages] in order when a button is tapped; rebuilds on demand.
class _Host extends StatefulWidget {
  const _Host({this.onShow});

  final void Function(BuildContext context)? onShow;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int builds = 0;

  @override
  Widget build(BuildContext context) {
    builds++;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => widget.onShow?.call(context),
              child: const Text('show'),
            ),
            TextButton(
              onPressed: () => setState(() {}),
              child: const Text('rebuild'),
            ),
            const TextField(),
          ],
        ),
      ),
    );
  }
}

Widget _app(void Function(BuildContext) onShow, {double scale = 1}) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: _Host(onShow: onShow),
    );

void main() {
  testWidgets('shows a floating error notice with the message', (tester) async {
    await tester.pumpWidget(_app((c) => showAppNotice(c, 'Could not save.')));
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Could not save.'), findsOneWidget);
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.behavior, SnackBarBehavior.floating);
    expect(bar.backgroundColor, AppTheme.light.colorScheme.errorContainer);
    expect(bar.showCloseIcon, isTrue);
  });

  testWidgets('the same message while showing is not shown twice', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app((c) {
        showAppNotice(c, 'Offline.');
        showAppNotice(c, 'Offline.');
      }),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Offline.'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('a different message replaces the stale one', (tester) async {
    var n = 0;
    await tester.pumpWidget(
      _app((c) => showAppNotice(c, n++ == 0 ? 'First.' : 'Second.')),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('First.'), findsOneWidget);

    await tester.tap(find.text('show'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('First.'), findsNothing);
    expect(find.text('Second.'), findsOneWidget);
  });

  testWidgets('rebuilds do not re-fire it, and it can show again after close', (
    tester,
  ) async {
    await tester.pumpWidget(_app((c) => showAppNotice(c, 'Again.')));
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('rebuild'));
    await tester.pump();
    expect(find.text('Again.'), findsOneWidget);

    // Close with the icon, then the same message may appear again.
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Again.'), findsNothing);
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Again.'), findsOneWidget);
  });

  testWidgets('swiping dismisses it', (tester) async {
    await tester.pumpWidget(_app((c) => showAppNotice(c, 'Swipe me.')));
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.drag(find.text('Swipe me.'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Swipe me.'), findsNothing);
  });

  testWidgets('the action fires its callback', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      _app(
        (c) => showAppNotice(
          c,
          'Could not load.',
          actionLabel: 'Retry',
          onAction: () => retried++,
        ),
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(retried, 1);
  });

  testWidgets('auto-hides', (tester) async {
    await tester.pumpWidget(_app((c) => showAppNotice(c, 'Gone soon.')));
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Gone soon.'), findsNothing);
  });

  testWidgets('is announced as a live region', (tester) async {
    await tester.pumpWidget(_app((c) => showAppNotice(c, 'Announce me.')));
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      find.ancestor(
        of: find.text('Announce me.'),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      ),
      findsWidgets,
    );
  });

  testWidgets('fits a 320 wide screen at text scale 1.0 with the keyboard up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      _app(
        (c) => showAppNotice(
          c,
          'Could not reach the server. Check your connection and try again.',
          actionLabel: 'Retry',
          onAction: () {},
        ),
        scale: 1.0,
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
    // Above the keyboard.
    expect(
      tester.getBottomLeft(find.byType(SnackBar)).dy,
      lessThanOrEqualTo(700 - 260),
    );
  });

  testWidgets('fits a 320 wide screen at text scale 2 without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        (c) => showAppNotice(
          c,
          'Could not reach the server. Check your connection and try again.',
          actionLabel: 'Retry',
          onAction: () {},
        ),
        scale: 2,
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.byType(SnackBar)).dy,
      greaterThanOrEqualTo(0),
    );
  });

  testWidgets('fits 320x700 at text scale 1.5 with the keyboard up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpWidget(
      _app(
        (c) => showAppNotice(
          c,
          // The longest copy the app uses (test fonts are wider than Inter,
          // so this is a pessimistic case).
          'Could not save your changes. Please try again.',
          actionLabel: 'Retry',
          onAction: () {},
        ),
        scale: 1.5,
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
    final box = tester.getRect(find.byType(SnackBar));
    expect(box.bottom, lessThanOrEqualTo(700 - 260));
    expect(box.top, greaterThanOrEqualTo(0));
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(320));
  });

  testWidgets('the action moves under the message at a large text size', (
    tester,
  ) async {
    Future<double> threshold(double scale) async {
      await tester.pumpWidget(
        _app(
          (c) => showAppNotice(
            c,
            'Could not refresh your history.',
            actionLabel: 'Retry',
            onAction: () {},
          ),
          scale: scale,
        ),
      );
      await tester.tap(find.text('show'));
      await tester.pump();
      final value = tester.widget<SnackBar>(find.byType(SnackBar))
          .actionOverflowThreshold!;
      await tester.pumpWidget(const SizedBox());
      return value;
    }

    expect(await threshold(1.0), 0.25);
    expect(await threshold(1.5), lessThan(0.25));
  });

  testWidgets('hideAppNotice clears it so the same message can return', (
    tester,
  ) async {
    var hide = false;
    await tester.pumpWidget(
      _app((c) {
        if (hide) hideAppNotice(c);
        showAppNotice(c, 'Same.');
      }),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Same.'), findsOneWidget);

    hide = true;
    await tester.tap(find.text('show'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Same.'), findsOneWidget);
  });

  testWidgets('info kind uses the neutral style, no error icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app((c) => showAppNotice(c, 'Sent.', kind: AppNoticeKind.info)),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byIcon(Icons.error_outline), findsNothing);
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.backgroundColor, AppTheme.light.colorScheme.onSurface);
  });
}
