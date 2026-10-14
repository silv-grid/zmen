import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/home/presentation/home_page.dart';
import 'package:zmen_mobile/features/kit/presentation/buy_kit_page.dart';

import 'helpers/fake_app_services.dart';

Future<void> _pumpHome(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 1500);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: fakeServicesBuilder,
      home: HomePage(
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

Future<void> _openKit(WidgetTester tester) async {
  await tester.tap(find.text('Buy Testing Kit'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tapping Buy Testing Kit opens the Coming To You Soon page', (
    tester,
  ) async {
    await _pumpHome(tester);
    await _openKit(tester);
    expect(find.byType(BuyKitPage), findsOneWidget);
    expect(find.text('Coming To You Soon'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Back to Home returns to Home', (tester) async {
    await _pumpHome(tester);
    await _openKit(tester);
    await tester.tap(find.text('Back to Home'));
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });

  testWidgets('the app bar back arrow returns to Home', (tester) async {
    await _pumpHome(tester);
    await _openKit(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(BuyKitPage), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
  });
}
