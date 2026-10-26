import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-138 (QA): one "Help & Testing Guide" row; a HelpPage of seven text
/// topics (no video parts) with the disclaimer last; initialTopic opens and
/// shows the matching topic.
class _User extends Fake implements User {
  @override
  String? get email => 'qa@example.com';
  @override
  String? get displayName => 'qa';
  @override
  String get uid => 'uid-138-qa';
  @override
  String? get photoURL => null;
}

class _Auth extends AuthRepository {
  @override
  User? get currentUser => _User();
  @override
  Stream<User?> get userChanges => Stream.value(_User());
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(393, 852),
  double scale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => fakeServicesBuilder(
        context,
        MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

const _order = [
  (HelpTopic.beforeYouBegin, 'Before you begin'),
  (HelpTopic.testingPh, 'Testing pH'),
  (HelpTopic.samplePhoto, 'The semen sample photo'),
  (HelpTopic.viscosity, 'Viscosity'),
  (HelpTopic.results, 'Reading your results'),
  (HelpTopic.photoTips, 'Tips for clear photos'),
  (HelpTopic.findingCare, 'Finding a hospital or doctor'),
];

const _disclaimer =
    'Screening support only, not a diagnosis. Please talk to a doctor about '
    'your results.';

/// Steps of [topic] currently built (a collapsed tile builds none).
int _shownSteps(HelpTopic topic) => HelpPage.topics[topic]!.$3
    .where((s) => find.textContaining(s).evaluate().isNotEmpty)
    .length;

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('Settings: one Help & Testing Guide row, the old two gone', (
    tester,
  ) async {
    await _pump(
      tester,
      AccountSettingsPage(auth: _Auth()),
      size: const Size(393, 2000),
    );
    expect(find.text('Help & Testing Guide'), findsOneWidget);
    expect(find.text('How to test and read your results'), findsOneWidget);
    expect(find.text('Help & Guides'), findsNothing);
    expect(find.text('Testing Kit Instructions'), findsNothing);
  });

  testWidgets('seven topics in order, then the disclaimer last', (
    tester,
  ) async {
    await _pump(tester, const HelpPage(), size: const Size(393, 2000));
    expect(HelpPage.topics.keys.toList(), _order.map((e) => e.$1).toList());
    var lastY = 0.0;
    for (final (_, title) in _order) {
      final y = tester.getTopLeft(find.text(title)).dy;
      expect(y, greaterThan(lastY), reason: title);
      lastY = y;
    }
    final disclaimer = find.text(_disclaimer);
    expect(disclaimer, findsOneWidget);
    expect(tester.getTopLeft(disclaimer).dy, greaterThan(lastY));
  });

  testWidgets('with every topic open: no video, tutorial or Watch parts, '
      'disclaimer still last', (tester) async {
    await _pump(tester, const HelpPage(), size: const Size(393, 6000));
    for (final (_, title) in _order) {
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
    }
    for (final (topic, _) in _order) {
      expect(_shownSteps(topic), HelpPage.topics[topic]!.$3.length);
    }
    final texts = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => r.text.toPlainText().toLowerCase())
        .toList();
    for (final word in ['video', 'tutorial', 'watch', 'play']) {
      expect(
        texts.where((t) => RegExp('\\b$word').hasMatch(t)),
        isEmpty,
        reason: word,
      );
    }
    expect(find.byIcon(Icons.play_arrow), findsNothing);
    expect(find.byIcon(Icons.play_circle_outline), findsNothing);
    final lastStep = HelpPage.topics[HelpTopic.findingCare]!.$3.last;
    expect(
      tester.getTopLeft(find.text(_disclaimer)).dy,
      greaterThan(tester.getTopLeft(find.textContaining(lastStep)).dy),
    );
  });

  for (final (topic, title) in _order) {
    testWidgets('initialTopic $title: only that topic open, on screen at '
        '393x852', (tester) async {
      await _pump(tester, HelpPage(initialTopic: topic));
      for (final (other, _) in _order) {
        expect(
          _shownSteps(other),
          other == topic ? HelpPage.topics[other]!.$3.length : 0,
          reason: '$other with initialTopic $topic',
        );
      }
      final top = tester.getTopLeft(find.text(title)).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(852 - 100), reason: '$title scrolled into view');
    });
  }

  testWidgets('the results topic quotes the SCORING.md thresholds', (
    tester,
  ) async {
    final steps = HelpPage.topics[HelpTopic.results]!.$3.join(' ');
    expect(steps, contains('pH 7.2 or higher'));
    expect(steps, contains('16 million per mL or higher'));
    expect(steps, contains('BPH Flagged is not a diagnosis'));
  });
}
