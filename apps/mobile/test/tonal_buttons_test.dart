import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

/// The fill the button is painting right now.
Color? _fill(WidgetTester tester) => tester
    .widget<Material>(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(Material),
      ),
    )
    .color;

Color? _labelColor(WidgetTester tester, String label) =>
    tester.widget<Text>(find.text(label)).style?.color;

void main() {
  group('TonalButton', () {
    testWidgets('uses the tonal fill with primary text', (tester) async {
      await tester.pumpWidget(
        _host(TonalButton(label: 'Call', onPressed: () {})),
      );
      expect(_fill(tester), AppColors.surfaceContainerLow);
      expect(_labelColor(tester, 'Call'), AppColors.primary);
    });

    testWidgets('fires its callback and shows an icon', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          TonalButton(label: 'Call', icon: Icons.call, onPressed: () => taps++),
        ),
      );
      expect(find.byIcon(Icons.call), findsOneWidget);
      await tester.tap(find.text('Call'));
      expect(taps, 1);
    });

    testWidgets('disabled is dimmed to 38 percent and inert', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(const TonalButton(label: 'Call')));
      final opacity = tester.widget<Opacity>(find.byType(Opacity).first);
      expect(opacity.opacity, 0.38);
      await tester.tap(find.text('Call'), warnIfMissed: false);
      expect(taps, 0);
    });

    testWidgets('loading hides the label and blocks taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          TonalButton(label: 'Call', loading: true, onPressed: () => taps++),
        ),
      );
      expect(find.text('Call'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      expect(taps, 0);
    });

    testWidgets('pressed darkens the fill', (tester) async {
      await tester.pumpWidget(
        _host(TonalButton(label: 'Call', onPressed: () {})),
      );
      final idle = _fill(tester)!;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(FilledButton)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        _fill(tester)!.computeLuminance(),
        lessThan(idle.computeLuminance()),
      );
      await gesture.up();
    });
  });

  group('DangerTonalButton', () {
    testWidgets('uses the soft error fill with error text', (tester) async {
      await tester.pumpWidget(
        _host(DangerTonalButton(label: 'Log Out', onPressed: () {})),
      );
      expect(_fill(tester), AppColors.errorSoft);
      expect(_labelColor(tester, 'Log Out'), AppColors.error);
    });

    testWidgets('disabled and loading behave like the other buttons', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const DangerTonalButton(label: 'Log Out')));
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.38);

      await tester.pumpWidget(
        _host(
          DangerTonalButton(label: 'Log Out', loading: true, onPressed: () {}),
        ),
      );
      expect(find.text('Log Out'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
