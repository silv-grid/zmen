import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/primary_button.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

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

    Color? fill(WidgetTester tester) => tester
        .widget<Material>(
          find.descendant(
            of: find.byType(FilledButton),
            matching: find.byType(Material),
          ),
        )
        .color;

    testWidgets('pressed darkens the fill on a normal tap', (tester) async {
      await tester.pumpWidget(
        _host(PrimaryButton(label: 'Continue', onPressed: () {})),
      );
      final idle = fill(tester)!;

      // Pointer down only, no long press: the press state must show on a
      // quick tap, which is what this guards.
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(FilledButton)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        fill(tester)!.computeLuminance(),
        lessThan(idle.computeLuminance()),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(fill(tester), idle);
    });

    testWidgets('a disabled button does not darken on a press', (tester) async {
      await tester.pumpWidget(_host(const PrimaryButton(label: 'Continue')));
      final idle = fill(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(FilledButton)),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(fill(tester), idle);
      await gesture.up();
    });

    testWidgets('disabled is dimmed to 38 percent', (tester) async {
      await tester.pumpWidget(_host(const PrimaryButton(label: 'Continue')));
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.38);
    });

    testWidgets('tone action uses the primaryAction fill', (tester) async {
      await tester.pumpWidget(
        _host(
          PrimaryButton(
            label: 'Capture',
            tone: PrimaryButtonTone.action,
            icon: Icons.photo_camera_outlined,
            onPressed: () {},
          ),
        ),
      );
      expect(fill(tester), AppColors.primaryAction);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
    });

    testWidgets('default tone uses the primary fill and is a pill', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(PrimaryButton(label: 'Continue', onPressed: () {})),
      );
      expect(fill(tester), AppColors.primary);
      expect(
        tester
            .widget<FilledButton>(find.byType(FilledButton))
            .style
            ?.shape
            ?.resolve({}),
        isA<StadiumBorder>(),
      );
    });

    testWidgets('outlined is a white pill with a primary outline', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(PrimaryButton.outlined(label: 'Buy', onPressed: () {})),
      );
      expect(fill(tester), AppColors.surfaceContainerLowest);
      final shape =
          tester
                  .widget<FilledButton>(find.byType(FilledButton))
                  .style!
                  .shape!
                  .resolve({})
              as StadiumBorder;
      expect(shape.side.color, AppColors.primary);
      expect(
        tester.widget<Text>(find.text('Buy')).style?.color,
        AppColors.primary,
      );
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
