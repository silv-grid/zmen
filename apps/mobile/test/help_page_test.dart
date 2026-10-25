import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/help/presentation/help_page.dart';

/// ELE-42: HelpPage uses the shared top bar, so its back arrow pops the route.
void main() {
  testWidgets('back arrow in the app bar pops HelpPage', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const HelpPage())),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byType(AppTopBar), findsOneWidget);
    expect(find.text('Help & Guides'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(HelpPage), findsNothing);
  });

  testWidgets('a tutorial row shows the not-bundled notice', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const HelpPage()),
    );
    await tester.tap(find.text('ZMEN pH Testing'));
    await tester.pump();

    expect(
      find.text('Tutorial videos are not bundled with this build yet.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('app-notice-info')), findsOneWidget);
  });

  testWidgets('tapping tutorials again shows one notice, not a stack', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const HelpPage()),
    );
    await tester.tap(find.text('ZMEN pH Testing'));
    await tester.pump();
    await tester.tap(find.text('Watch Now'));
    await tester.pump();
    expect(
      find.text('Tutorial videos are not bundled with this build yet.'),
      findsOneWidget,
    );
  });
}
