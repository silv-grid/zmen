import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/data/repositories/auth_repository.dart';
import 'package:zmen_mobile/data/services/ai_client.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';
import 'package:zmen_mobile/features/profile/presentation/account_settings_page.dart';
import 'package:zmen_mobile/features/test/domain/test_flow_state.dart';
import 'package:zmen_mobile/features/test/presentation/semen_test_page.dart';
import 'package:zmen_mobile/features/test/presentation/viscosity_test_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';
import 'helpers/text_lines.dart';

/// ELE-138 (user decision): one "Help & Testing Guide" entry in Settings, and
/// text topics instead of placeholder videos.
class _NoClient extends Fake implements AiClient {}

class _User extends Fake implements User {
  @override
  String? get email => 'ada@example.com';
  @override
  String? get displayName => 'ada';
  @override
  String get uid => 'uid-138';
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
  await tester.pump();
}

const _topicTitles = [
  'Before you begin',
  'Testing pH',
  'The semen sample photo',
  'Viscosity',
  'Reading your results',
  'Tips for clear photos',
  'Finding a hospital or doctor',
];

/// A collapsed ExpansionTile does not build its steps.
bool _expanded(WidgetTester tester, String title) {
  final steps = HelpPage.topics.values.firstWhere((t) => t.$2 == title).$3;
  return find.textContaining(steps.first).evaluate().isNotEmpty;
}

/// No word of [finder]'s text is split over two lines.
void _noMidWordBreak(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final text = paragraph.text.toPlainText();
  for (final box in paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  )) {
    expect(box.right - box.left, greaterThan(0));
  }
  var offset = 0;
  for (final word in text.split(' ')) {
    if (word.length > 1) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: offset, extentOffset: offset + word.length),
      );
      final tops = boxes.map((b) => b.top.round()).toSet();
      expect(tops.length, 1, reason: '"$word" broken across lines in "$text"');
    }
    offset += word.length + 1;
  }
}

void main() {
  setUpAll(loadBundledFonts);

  group('Settings', () {
    testWidgets('one Help & Testing Guide row opens HelpPage', (tester) async {
      await _pump(tester, AccountSettingsPage(auth: _Auth()));

      expect(find.text('Help & Guides'), findsNothing);
      expect(find.text('Testing Kit Instructions'), findsNothing);
      expect(
        find.widgetWithText(SettingsRow, 'Help & Testing Guide'),
        findsOneWidget,
      );
      expect(
        find.text('How to test and read your results'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Help & Testing Guide'));
      await tester.tap(find.text('Help & Testing Guide'));
      await tester.pumpAndSettle();
      expect(find.byType(HelpPage), findsOneWidget);
    });
  });

  group('HelpPage', () {
    testWidgets('titled Help & Testing Guide, with no videos', (tester) async {
      await _pump(tester, const HelpPage());

      expect(find.text('Help & Testing Guide'), findsOneWidget);
      for (final gone in [
        'FEATURED VIDEO',
        'Watch Now',
        'Video Tutorials',
        'ZMEN App: Introduction',
      ]) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      expect(find.byIcon(Icons.play_circle_outline), findsNothing);
    });

    testWidgets('lists the seven topics, all collapsed', (tester) async {
      await _pump(tester, const HelpPage());

      for (final title in _topicTitles) {
        await tester.ensureVisible(find.text(title));
        expect(find.text(title), findsOneWidget, reason: title);
        expect(_expanded(tester, title), isFalse, reason: title);
      }
    });

    testWidgets('a topic expands in place with numbered steps, then '
        'collapses', (tester) async {
      await _pump(tester, const HelpPage());

      await tester.tap(find.text('Before you begin'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Refrain from ejaculation for 2 to 5 days'),
        findsOneWidget,
      );
      expect(find.textContaining('1.  Refrain'), findsOneWidget);
      expect(find.textContaining('5.  Confirm'), findsOneWidget);
      expect(find.byType(HelpPage), findsOneWidget);

      await tester.tap(find.text('Before you begin'));
      await tester.pumpAndSettle();
      expect(_expanded(tester, 'Before you begin'), isFalse);
    });

    testWidgets('Reading your results gives the SCORING.md references', (
      tester,
    ) async {
      await _pump(tester, const HelpPage());

      await tester.ensureVisible(find.text('Reading your results'));
      await tester.tap(find.text('Reading your results'));
      await tester.pumpAndSettle();
      expect(find.textContaining('pH 7.2 or higher'), findsOneWidget);
      expect(
        find.textContaining('sperm concentration 16 million per mL'),
        findsOneWidget,
      );
    });

    testWidgets('ends with the not-a-diagnosis note', (tester) async {
      await _pump(tester, const HelpPage());

      final note = find.byType(InfoNote);
      await tester.ensureVisible(note);
      expect(
        find.descendant(
          of: note,
          matching: find.textContaining(
            'Screening support only, not a diagnosis.',
          ),
        ),
        findsOneWidget,
      );
      // Below every topic.
      expect(
        tester.getRect(note).top,
        greaterThan(
          tester.getRect(find.text('Finding a hospital or doctor')).bottom,
        ),
      );
    });

    testWidgets('initialTopic opens with that topic expanded and in view', (
      tester,
    ) async {
      await _pump(
        tester,
        const HelpPage(initialTopic: HelpTopic.viscosity),
        size: const Size(320, 700),
        scale: 1.5,
      );
      await tester.pumpAndSettle();

      expect(_expanded(tester, 'Viscosity'), isTrue);
      expect(_expanded(tester, 'Testing pH'), isFalse);
      final step = find.textContaining('This step is optional');
      expect(step, findsOneWidget);
      final title = tester.getRect(find.text('Viscosity'));
      expect(title.top, greaterThanOrEqualTo(0));
      expect(title.bottom, lessThanOrEqualTo(700));
    });

    testWidgets('topic icons show at 393 x1.0', (tester) async {
      await _pump(tester, const HelpPage());
      expect(find.byType(IconCircle), findsNWidgets(7));
    });

    testWidgets('topic icons all drop together at 320 x2.0 rather than break '
        '"Viscosity"', (tester) async {
      await _pump(
        tester,
        const HelpPage(),
        size: const Size(320, 700),
        scale: 2,
      );
      expect(find.byType(IconCircle), findsNothing);
    });

    for (final size in const [Size(393, 852), Size(320, 700)]) {
      for (final scale in const [1.0, 1.5, 2.0]) {
        testWidgets('every topic fits with no mid-word break at '
            '${size.width.toInt()} x$scale', (tester) async {
          await _pump(tester, const HelpPage(), size: size, scale: scale);
          for (final title in _topicTitles) {
            await tester.ensureVisible(find.text(title));
            await tester.tap(find.text(title));
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);

          final texts = find.descendant(
            of: find.byType(HelpPage),
            matching: find.byType(RichText),
          );
          for (final element in texts.evaluate()) {
            final finder = find.byElementPredicate((e) => e == element);
            final paragraph = tester.renderObject<RenderParagraph>(finder);
            if (paragraph.text.toPlainText().trim().isEmpty) continue;
            // Icon glyphs are drawn as unscaled text, and the shared top
            // bar caps its title's scale on purpose.
            var skip = false;
            element.visitAncestorElements((a) {
              skip = a.widget is Icon || a.widget is AppTopBar;
              return !skip;
            });
            if (skip) continue;
            _noMidWordBreak(tester, finder);
            // Text is never scaled down below the system size.
            expect(
              paragraph.textScaler.scale(1),
              scale,
              reason: paragraph.text.toPlainText(),
            );
            expect(lineCount(paragraph), greaterThanOrEqualTo(1));
          }
        });
      }
    }
  });

  group('phase guide links', () {
    testWidgets('Phase 2 guide opens the sample photo topic', (tester) async {
      await _pump(
        tester,
        SemenTestPage(
          flowState: TestFlowState(phLevel: 7.4),
          client: _NoClient(),
        ),
      );
      await tester.ensureVisible(find.text('Card Guide Help'));
      await tester.tap(find.text('Card Guide Help'));
      await tester.pumpAndSettle();

      expect(find.textContaining('tutorial here'), findsNothing);
      await tester.tap(find.text('Read the sample photo guide'));
      await tester.pumpAndSettle();

      expect(find.byType(HelpPage), findsOneWidget);
      expect(_expanded(tester, 'The semen sample photo'), isTrue);
      expect(_expanded(tester, 'Viscosity'), isFalse);
    });

    testWidgets('Phase 3 guide opens the viscosity topic', (tester) async {
      await _pump(
        tester,
        ViscosityTestPage(
          flowState: TestFlowState(phLevel: 7.2, spermConcentration: 61),
          client: _NoClient(),
        ),
      );
      await tester.ensureVisible(find.text('Card Guide Help'));
      await tester.tap(find.text('Card Guide Help'));
      await tester.pumpAndSettle();

      expect(find.textContaining('tutorial here'), findsNothing);
      await tester.tap(find.text('Read the viscosity guide'));
      await tester.pumpAndSettle();

      expect(find.byType(HelpPage), findsOneWidget);
      expect(_expanded(tester, 'Viscosity'), isTrue);
    });

    testWidgets('the link has a 48 px tap target', (tester) async {
      await _pump(
        tester,
        const Scaffold(
          body: HelpTopicLink(
            topic: HelpTopic.viscosity,
            label: 'Read the viscosity guide',
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(TextButton)).height,
        greaterThanOrEqualTo(48),
      );
    });
  });
}
