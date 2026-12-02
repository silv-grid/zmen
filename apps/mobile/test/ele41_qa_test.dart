import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/features/legal/presentation/privacy_terms_page.dart';
import 'package:zmen_mobile/features/test/domain/who_reference.dart';

Future<String> _pageText(WidgetTester tester) async {
  tester.view.physicalSize = const Size(393, 5000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.light, home: const PrivacyTermsPage()),
  );
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .join('\n');
}

bool _normal(double ph, double concentration) => WhoReference.buildMetrics(
  spermConcentration: concentration,
  phLevel: ph,
).every((m) => m.isNormal);

void main() {
  group('ELE-41 the page quotes the thresholds the app applies', () {
    test('the app treats 16 million/mL and pH 7.2 as the lower bounds', () {
      expect(_normal(7.5, 16), isTrue);
      expect(_normal(7.5, 15.9), isFalse);
      expect(_normal(7.2, 20), isTrue);
      expect(_normal(7.1, 20), isFalse);
    });

    testWidgets('the page text says 16 million/mL and pH 7.2', (tester) async {
      final text = await _pageText(tester);
      expect(text, contains('at least 16 million/mL'));
      expect(text, contains('pH at least 7.2'));
    });
  });

  group('ELE-41 stays truthful beyond the banned list', () {
    testWidgets('no encryption, retention or deletion promise', (tester) async {
      final text = (await _pageText(tester)).toLowerCase();
      for (final banned in const [
        'encrypt',
        'end-to-end',
        'gdpr',
        'soc 2',
        'iso 27001',
        'delete your data within',
        'erase',
        'we never share',
        'never share',
        'anonymi',
        'on your device only',
        'consent',
        'i agree',
        'accept',
      ]) {
        expect(text, isNot(contains(banned)), reason: 'banned: $banned');
      }
    });

    testWidgets('names every external service the app talks to', (tester) async {
      final text = await _pageText(tester);
      expect(text, contains('Firebase'));
      expect(text, contains('ZMEN AI server'));
      expect(text, contains('OpenStreetMap'));
      expect(text, contains('Overpass'));
    });

    testWidgets('says the location is rounded and not stored', (tester) async {
      final text = await _pageText(tester);
      expect(text, contains('rounded'));
      expect(text, contains('does not store your location'));
    });
  });
}
