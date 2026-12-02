import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'helpers/fake_app_services.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/test_result_page.dart';

Widget _host(Widget child, {bool reduceMotion = false}) => MaterialApp(
  theme: AppTheme.light,
  builder: fakeServicesBuilder,
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: child,
  ),
);

Widget _report() => TestResultPage(
  flowState: TestFlowState(phLevel: 7.2, spermConcentration: 61),
  classificationResult: 'Normal',
);

/// "Normal" also appears as a biomarker status, so the verdict block is
/// located by its unique title instead.
final _verdict = find.text('Normal Screening Result');

double _verdictOpacity(WidgetTester tester) {
  final opacities = tester.widgetList<Opacity>(
    find.ancestor(of: _verdict, matching: find.byType(Opacity)),
  );
  return opacities.isEmpty ? 1 : opacities.first.opacity;
}

void main() {
  group('AppMotion', () {
    testWidgets('collapses durations when the OS asks for reduced motion', (
      tester,
    ) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
          reduceMotion: true,
        ),
      );

      expect(AppMotion.isReduced(ctx), isTrue);
      expect(AppMotion.scale(ctx, AppMotion.focal), Duration.zero);
    });

    testWidgets('keeps durations when motion is allowed', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox();
            },
          ),
        ),
      );

      expect(AppMotion.isReduced(ctx), isFalse);
      expect(AppMotion.scale(ctx, AppMotion.focal), AppMotion.focal);
    });
  });

  group('Verdict arrival', () {
    testWidgets('settles to fully visible', (tester) async {
      await tester.pumpWidget(_host(_report()));
      await tester.pumpAndSettle();

      expect(_verdict, findsOneWidget);
      expect(_verdictOpacity(tester), 1);
    });

    testWidgets('is already visible under reduced motion', (tester) async {
      await tester.pumpWidget(_host(_report(), reduceMotion: true));
      await tester.pump();

      // The verdict is the content. It must never be gated behind an
      // animation the user asked not to run.
      expect(_verdict, findsOneWidget);
      expect(_verdictOpacity(tester), 1);
    });

    testWidgets('actually animates in, then finishes', (tester) async {
      await tester.pumpWidget(_host(_report()));

      // Past the stagger delay but partway through the curve.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 120));
      expect(_verdictOpacity(tester), lessThan(1));

      await tester.pumpAndSettle();
      expect(_verdictOpacity(tester), 1);
    });
  });

  group('PhaseHeader progress', () {
    testWidgets('animates toward the phase value rather than snapping', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Scaffold(
            body: PhaseHeader(
              progress: 1,
              phaseLabel: 'Phase One',
              title: 'pH Testing',
            ),
          ),
        ),
      );
      await tester.pump();

      final mid = tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value!;
      expect(mid, lessThan(1));

      await tester.pumpAndSettle();
      final settled = tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value!;
      expect(settled, 1);
    });

    testWidgets('reports progress to screen readers', (tester) async {
      await tester.pumpWidget(
        _host(
          const Scaffold(
            body: PhaseHeader(
              progress: 2 / 3,
              phaseLabel: 'Phase Two',
              title: 'Semen Image Processing',
            ),
          ),
        ),
      );

      expect(find.bySemanticsLabel('Test progress'), findsOneWidget);
    });
  });
}
