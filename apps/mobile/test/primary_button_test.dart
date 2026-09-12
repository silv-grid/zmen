import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/primary_button.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  group('PrimaryButton', () {
    testWidgets('fires its callback when enabled', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(PrimaryButton(label: 'Continue', onPressed: () => taps++)),
      );

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(taps, 1);
    });

    testWidgets('a null callback makes the button inert', (tester) async {
      await tester.pumpWidget(_host(const PrimaryButton(label: 'Continue')));

      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('loading hides the label and blocks taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          PrimaryButton(
            label: 'Continue',
            loading: true,
            onPressed: () => taps++,
          ),
        ),
      );

      // The label is replaced so a double submit cannot be aimed at it.
      expect(find.text('Continue'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(taps, 0);
    });

    testWidgets('keeps a constant height across states', (tester) async {
      await tester.pumpWidget(
        _host(PrimaryButton(label: 'Continue', onPressed: () {})),
      );
      final idle = tester.getSize(find.byType(FilledButton)).height;

      await tester.pumpWidget(
        _host(
          PrimaryButton(label: 'Continue', loading: true, onPressed: () {}),
        ),
      );
      await tester.pump();
      final busy = tester.getSize(find.byType(FilledButton)).height;

      // A jumping button would shift everything below it mid-upload.
      expect(busy, idle);
    });

    testWidgets('shows the press state on a normal tap', (tester) async {
      await tester.pumpWidget(
        _host(PrimaryButton(label: 'Continue', onPressed: () {})),
      );

      double scaleOf() => tester
          .widget<AnimatedScale>(find.byType(AnimatedScale))
          .scale;

      expect(scaleOf(), 1);

      // Pointer down only — no long press. A tap recognizer here would lose
      // the gesture arena to the button's own InkWell and never fire on a
      // quick tap, which is what this guards.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(FilledButton)),
      );
      await tester.pump();
      expect(scaleOf(), lessThan(1));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(scaleOf(), 1);
    });

    testWidgets('a disabled button does not react to a press', (tester) async {
      await tester.pumpWidget(_host(const PrimaryButton(label: 'Continue')));

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(FilledButton)),
      );
      await tester.pump();

      expect(
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
        1,
      );
      await gesture.up();
    });

    testWidgets('every variant is reachable to a screen reader', (
      tester,
    ) async {
      for (final variant in AppButtonVariant.values) {
        await tester.pumpWidget(
          _host(
            PrimaryButton(
              label: 'Continue',
              variant: variant,
              onPressed: () {},
            ),
          ),
        );

        expect(
          find.bySemanticsLabel('Continue'),
          findsWidgets,
          reason: 'variant $variant lost its semantics label',
        );
      }
    });
  });
}
