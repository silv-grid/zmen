import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_terms_page.dart';

/// Pushes the page on top of a stub route so Return has something to pop to.
Future<void> _pumpPage(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 5000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: Text('root')),
    ),
  );
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.push(
    MaterialPageRoute<void>(builder: (_) => const PrivacyTermsPage()),
  );
  await tester.pumpAndSettle();
}

String _allText(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .join('\n');

void main() {
  group('PrivacyTermsPage', () {
    testWidgets('shows the title, chip, highlights and five sections', (
      tester,
    ) async {
      await _pumpPage(tester);

      expect(find.text('Privacy And Terms'), findsOneWidget);
      expect(find.text('LEGAL'), findsOneWidget);
      expect(find.text('Privacy Policy & Terms of Service'), findsOneWidget);
      expect(find.text('Key Privacy Highlights'), findsOneWidget);
      for (var n = 1; n <= 5; n++) {
        expect(find.text('SECTION $n'), findsOneWidget);
      }
      expect(find.text('Return'), findsOneWidget);
    });

    testWidgets('carries the screening-support disclaimer', (tester) async {
      await _pumpPage(tester);
      expect(_allText(tester).toLowerCase(), contains('not a diagnosis'));
    });

    testWidgets('states the true data flows', (tester) async {
      await _pumpPage(tester);
      final text = _allText(tester);

      expect(text, contains('sent to the ZMEN AI server'));
      expect(text, contains('Only numbers are saved'));
      expect(text, contains('Overpass'));
      expect(text, contains('no option to delete'));
    });

    testWidgets('says location may go to Nominatim to fill the address', (
      tester,
    ) async {
      await _pumpPage(tester);
      final text = _allText(tester);

      expect(text, contains('Nominatim'));
      expect(text, contains('fill in your address'));
      expect(text, contains('only saved if you tap Save'));
    });

    testWidgets('makes none of the claims the app does not fulfil', (
      tester,
    ) async {
      await _pumpPage(tester);
      final text = _allText(tester).toLowerCase();

      for (final banned in const [
        'aes-256',
        'hipaa',
        'tls',
        '60 seconds',
        'on-device',
        'never uploaded',
        'audit',
        'cartridge',
        'download pdf',
        'accept & return',
        'compliance',
      ]) {
        expect(text, isNot(contains(banned)), reason: 'banned: $banned');
      }
    });

    testWidgets('Return pops the page', (tester) async {
      await _pumpPage(tester);

      await tester.tap(find.text('Return'));
      await tester.pumpAndSettle();

      expect(find.byType(PrivacyTermsPage), findsNothing);
      expect(find.text('root'), findsOneWidget);
    });
  });
}
