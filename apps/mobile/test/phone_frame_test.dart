import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/phone_frame.dart';

/// The frame defaults to `kIsWeb`, which is always false under `flutter
/// test`, so these force it on to exercise the constrained path.
Widget _app(Widget home, {bool? enabled = true}) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) =>
      PhoneFrame(enabled: enabled, child: child ?? const SizedBox.shrink()),
  home: home,
);

/// A page taller than any viewport, so scrolling is always required.
class _TallPage extends StatelessWidget {
  const _TallPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SingleChildScrollView(
      child: Column(
        children: [
          for (var i = 0; i < 40; i++)
            SizedBox(height: 60, child: Text('row $i')),
        ],
      ),
    ),
  );
}

Future<void> _setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('PhoneFrame', () {
    testWidgets('caps the app width on a wide viewport', (tester) async {
      await _setSize(tester, const Size(1600, 900));
      await tester.pumpWidget(_app(const _TallPage()));
      await tester.pumpAndSettle();

      final width = tester.getSize(find.byType(Scaffold)).width;
      expect(width, lessThanOrEqualTo(PhoneFrame.maxWidth));
    });

    testWidgets('leaves a phone-width viewport untouched', (tester) async {
      await _setSize(tester, const Size(393, 852));
      await tester.pumpWidget(_app(const _TallPage()));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(Scaffold)).width, 393);
    });

    testWidgets('centres the frame horizontally', (tester) async {
      await _setSize(tester, const Size(1600, 900));
      await tester.pumpWidget(_app(const _TallPage()));
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(Scaffold));
      expect(rect.center.dx, closeTo(800, 1));
    });

    testWidgets('is inert off the web, so devices are never letterboxed', (
      tester,
    ) async {
      // A phone in landscape (852x393) and every tablet are over the cap.
      // Clipping those would be a bug, not a preview — so the frame must
      // default to off anywhere but the web.
      await _setSize(tester, const Size(1600, 900));
      await tester.pumpWidget(_app(const _TallPage(), enabled: null));
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(Scaffold)).width, 1600);
    });

    testWidgets('reports the constrained width to MediaQuery', (tester) async {
      await _setSize(tester, const Size(1600, 900));

      late double reported;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              reported = MediaQuery.sizeOf(context).width;
              return const _TallPage();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Otherwise anything measuring MediaQuery — SafeArea included — would
      // describe the full window while being laid out into a 480pt column.
      expect(reported, PhoneFrame.maxWidth);
    });

    testWidgets('drops horizontal safe-area insets inside the column', (
      tester,
    ) async {
      await _setSize(tester, const Size(1600, 900));
      tester.view.viewPadding = const FakeViewPadding(left: 44, right: 44);
      tester.view.padding = const FakeViewPadding(left: 44, right: 44);

      late EdgeInsets reported;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              reported = MediaQuery.paddingOf(context);
              return const _TallPage();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // A notch inset belongs to the screen edge, not to a column floating in
      // the middle of a browser window.
      expect(reported.left, 0);
      expect(reported.right, 0);
    });

    testWidgets('does not break scrolling inside the frame', (tester) async {
      // The frame clips and constrains the whole app, so it is exactly the
      // kind of wrapper that can swallow pointer events. This proves it does
      // not.
      await _setSize(tester, const Size(1600, 900));
      await tester.pumpWidget(_app(const _TallPage()));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();

      // Asserted on position rather than on which rows are findable:
      // SingleChildScrollView builds every child regardless of visibility, so
      // `findsNothing` would never hold no matter how far it scrolled.
      expect(tester.getRect(find.text('row 0')).top, lessThan(-500));
    });

    testWidgets('scrolling still works at phone width', (tester) async {
      await _setSize(tester, const Size(393, 852));
      await tester.pumpWidget(_app(const _TallPage()));
      await tester.pumpAndSettle();

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();

      expect(tester.getRect(find.text('row 0')).top, lessThan(-500));
    });
  });
}
