import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/capture_phase_layout.dart';
import 'package:zmen_mobile/features/test/presentation/finished_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

import 'helpers/fake_app_services.dart';

final _requests = <Map<String, dynamic>>[];

AiClient _client({Map<String, dynamic>? body, int status = 200}) {
  return AiClient(
    baseUrl: 'http://ai.test',
    httpClient: MockClient((http.Request request) async {
      _requests.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode(body ?? {'classification_result': 'Normal'}),
        status,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

Future<void> _pump(
  WidgetTester tester,
  AiClient client, {
  TestFlowState? flowState,
}) async {
  tester.view.physicalSize = const Size(393, 852);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: ViscosityTestPage(
        flowState:
            flowState ?? TestFlowState(phLevel: 7.2, spermConcentration: 61),
        client: client,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _tapAsync(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await tester.pump();
}

int _doneSegments(WidgetTester tester) => tester
    .widgetList<AnimatedContainer>(
      find.byWidgetPredicate(
        (w) =>
            w is AnimatedContainer &&
            (w.key as ValueKey?)?.value.toString().startsWith(
                  'phase-segment',
                ) ==
                true,
      ),
    )
    .where((c) => (c.decoration as BoxDecoration).color == AppColors.primary)
    .length;

void main() {
  setUp(_requests.clear);

  testWidgets('shows the Phase 3 layout with all three segments done', (
    tester,
  ) async {
    await _pump(tester, _client());

    expect(find.byIcon(Icons.close), findsOneWidget);
    expect(_doneSegments(tester), 3);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.text('Finish Test'), findsOneWidget);
    expect(find.text('Skip This Step'), findsOneWidget);
    expect(find.text('Card Guide Help'), findsOneWidget);
    expect(find.text('Capture'), findsNothing);
    expect(find.textContaining('Viscosity (45)'), findsOneWidget);
  });

  testWidgets('Finish Test carries the same glow as Capture', (tester) async {
    await _pump(tester, _client());

    final glow = find.ancestor(
      of: find.text('Finish Test'),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            (w.decoration as BoxDecoration).boxShadow == captureGlowShadow,
      ),
    );
    expect(glow, findsOneWidget);
  });

  testWidgets('no cm unit appears anywhere', (tester) async {
    await _pump(tester, _client());

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');
    expect(texts.where((t) => RegExp(r'\bcm\b').hasMatch(t)), isEmpty);
  });

  testWidgets('Card Guide Help keeps the optional-step note and the guide link', (
    tester,
  ) async {
    await _pump(tester, _client());

    await tester.ensureVisible(find.text('Card Guide Help'));
    await tester.pump();
    await tester.tap(find.text('Card Guide Help'));
    await tester.pumpAndSettle();

    expect(find.textContaining('This step is optional'), findsOneWidget);
    // ELE-138: a link to the Help & Testing Guide replaces the video line.
    expect(find.text('Read the viscosity guide'), findsOneWidget);
  });

  testWidgets('close asks before exiting and Keep testing stays', (
    tester,
  ) async {
    await _pump(tester, _client());

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Exit the test?'), findsOneWidget);

    await tester.tap(find.text('Keep testing'));
    await tester.pumpAndSettle();
    expect(find.text('Exit the test?'), findsNothing);
    expect(find.byType(ViscosityTestPage), findsOneWidget);
  });

  testWidgets('Finish Test sends the slider value and records it', (
    tester,
  ) async {
    await _pump(tester, _client());

    tester.widget<Slider>(find.byType(Slider)).onChanged!(80);
    await tester.pump();
    expect(find.textContaining('Viscosity (80)'), findsOneWidget);

    await _tapAsync(tester, find.text('Finish Test'));
    await tester.pump();

    expect(_requests, hasLength(1));
    expect(_requests.single, {
      'sperm_concentration': 61.0,
      'viscosity': 80.0,
      'ph_level': 7.2,
    });
    final next = tester.widget<FinishedTestPage>(find.byType(FinishedTestPage));
    expect(next.flowState.viscosity, 80);
    expect(next.classificationResult, 'Normal');
  });

  testWidgets('Skip records viscosity null and sends the midpoint', (
    tester,
  ) async {
    await _pump(tester, _client());

    await _tapAsync(tester, find.text('Skip This Step'));
    await tester.pump();

    expect(_requests.single['viscosity'], 50.0);
    expect(_requests.single['sperm_concentration'], 61.0);
    expect(_requests.single['ph_level'], 7.2);
    final next = tester.widget<FinishedTestPage>(find.byType(FinishedTestPage));
    expect(next.flowState.viscosity, isNull);
  });

  testWidgets('a missing classification shows the error and stays', (
    tester,
  ) async {
    await _pump(tester, _client(body: {}));

    await _tapAsync(tester, find.text('Finish Test'));

    expect(
      find.text('The classifier did not return a result.'),
      findsOneWidget,
    );
    expect(find.byType(FinishedTestPage), findsNothing);
    expect(find.text('Finish Test'), findsOneWidget);
    expect(find.text('Skip This Step'), findsOneWidget);
  });

  testWidgets('without pH or concentration nothing is sent', (tester) async {
    await _pump(tester, _client(), flowState: TestFlowState(phLevel: 7.2));

    await _tapAsync(tester, find.text('Finish Test'));

    expect(_requests, isEmpty);
    expect(find.byType(FinishedTestPage), findsNothing);
  });

  testWidgets('Exit in the confirmation leaves the flow back to the root', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ViscosityTestPage(
                    flowState: TestFlowState(
                      phLevel: 7.2,
                      spermConcentration: 61,
                    ),
                    client: _client(),
                  ),
                ),
              ),
              child: const Text('root'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('root'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exit'));
    await tester.pumpAndSettle();

    expect(find.byType(ViscosityTestPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
    expect(_requests, isEmpty);
  });

  testWidgets('while the prediction runs the slider and Skip are inert', (
    tester,
  ) async {
    final reply = Completer<http.Response>();
    final client = AiClient(
      baseUrl: 'http://ai.test',
      httpClient: MockClient((_) => reply.future),
    );
    await _pump(tester, client);

    await _tapAsync(tester, find.text('Finish Test'));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    expect(
      tester.widget<TonalButton>(find.byType(TonalButton)).onPressed,
      isNull,
    );

    reply.complete(
      http.Response(
        jsonEncode({'classification_result': 'Normal'}),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(FinishedTestPage), findsOneWidget);
  });
}
