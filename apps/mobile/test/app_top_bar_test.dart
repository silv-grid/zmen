import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

Widget _host(PreferredSizeWidget appBar) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(appBar: appBar, body: const SizedBox()),
);

Color _iconColor(WidgetTester tester, IconData icon) =>
    tester.widget<Icon>(find.byIcon(icon)).color!;

void main() {
  // Measured from ui/ PNGs (Account Settings, Reminders, Phase 1): the bar is
  // 64 dp tall and the title starts 68 dp from the left edge.
  group('AppTopBar matches the ui/ PNGs', () {
    testWidgets('is 64 dp tall', (tester) async {
      await tester.pumpWidget(_host(AppTopBar(title: 'Test', onLeading: () {})));
      expect(tester.getSize(find.byType(AppBar)).height, 64);
    });

    testWidgets('title starts 68 dp from the left edge', (tester) async {
      await tester.pumpWidget(_host(AppTopBar(title: 'Test', onLeading: () {})));
      expect(tester.getTopLeft(find.text('Test')).dx, 68);
    });

    testWidgets('back arrow and close X use dark onSurface', (tester) async {
      await tester.pumpWidget(_host(AppTopBar(title: 'Test', onLeading: () {})));
      expect(_iconColor(tester, Icons.arrow_back), AppColors.onSurface);
      await tester.pumpWidget(
        _host(
          AppTopBar(
            title: '',
            leading: TopBarLeading.close,
            onLeading: () {},
          ),
        ),
      );
      expect(_iconColor(tester, Icons.close), AppColors.onSurface);
    });

    testWidgets('backChevron shows a chevron, not an arrow', (tester) async {
      var backs = 0;
      await tester.pumpWidget(
        _host(
          AppTopBar(
            title: 'Test',
            leading: TopBarLeading.backChevron,
            onLeading: () => backs++,
          ),
        ),
      );
      expect(find.byIcon(Icons.arrow_back_ios_new), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(_iconColor(tester, Icons.arrow_back_ios_new), AppColors.onSurface);
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      expect(backs, 1);
    });

    testWidgets('title is 20 / w600 heading font', (tester) async {
      await tester.pumpWidget(_host(AppTopBar(title: 'Test', onLeading: () {})));
      final style = tester.widget<DefaultTextStyle>(
        find.ancestor(
          of: find.text('Test'),
          matching: find.byType(DefaultTextStyle),
        ).first,
      ).style;
      expect(style.fontSize, 20);
      expect(style.fontWeight, FontWeight.w600);
    });

    testWidgets('leading none shows no leading widget and the title moves to '
        'the page gutter', (tester) async {
      await tester.pumpWidget(
        _host(const AppTopBar(title: 'Test', leading: TopBarLeading.none)),
      );
      expect(find.byType(PageBackButton), findsNothing);
      expect(find.byType(HeaderIconButton), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      expect(tester.getTopLeft(find.text('Test')).dx, AppSpacing.pageGutter);
    });

    testWidgets('the close X calls onLeading', (tester) async {
      var closes = 0;
      await tester.pumpWidget(
        _host(
          AppTopBar(
            title: 'Test',
            leading: TopBarLeading.close,
            onLeading: () => closes++,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.close));
      expect(closes, 1);
    });

    testWidgets('trailing actions render after the title', (tester) async {
      await tester.pumpWidget(
        _host(
          AppTopBar(
            title: 'Test',
            onLeading: () {},
            actions: const [Icon(Icons.search)],
          ),
        ),
      );
      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(
        tester.getCenter(find.byIcon(Icons.search)).dx,
        greaterThan(tester.getCenter(find.text('Test')).dx),
      );
    });
  });
}
