import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

Widget _host(Widget child, {PreferredSizeWidget? appBar}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(appBar: appBar, body: child),
);

Widget _navHost({
  int currentIndex = 0,
  ValueChanged<int>? onTab,
  VoidCallback? onTest,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: const SizedBox.expand(),
    bottomNavigationBar: BottomNav(
      currentIndex: currentIndex,
      onTabSelected: onTab ?? (_) {},
      onTestPressed: onTest ?? () {},
    ),
  ),
);

void main() {
  group('AppTopBar', () {
    testWidgets('left-aligned title with a back arrow that fires', (
      tester,
    ) async {
      var backs = 0;
      await tester.pumpWidget(
        _host(
          const SizedBox(),
          appBar: AppTopBar(title: 'Find A Hospital', onLeading: () => backs++),
        ),
      );
      expect(find.text('Find A Hospital'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      // Left-aligned: the title starts in the left half of the screen.
      expect(
        tester.getTopLeft(find.text('Find A Hospital')).dx,
        lessThan(
          tester.view.physicalSize.width / tester.view.devicePixelRatio / 2,
        ),
      );
      await tester.tap(find.byIcon(Icons.arrow_back));
      expect(backs, 1);
    });

    testWidgets('close leading for the test flow', (tester) async {
      var closes = 0;
      await tester.pumpWidget(
        _host(
          const SizedBox(),
          appBar: AppTopBar(
            title: 'Test',
            leading: TopBarLeading.close,
            onLeading: () => closes++,
          ),
        ),
      );
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      await tester.tap(find.byIcon(Icons.close));
      expect(closes, 1);
    });

    testWidgets('no leading and trailing actions', (tester) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(),
          appBar: const AppTopBar(
            title: 'Reports',
            leading: TopBarLeading.none,
            actions: [Icon(Icons.download)],
          ),
        ),
      );
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      expect(find.byIcon(Icons.download), findsOneWidget);
    });

    testWidgets('leading control keeps a 48dp touch target', (tester) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(),
          appBar: AppTopBar(title: 'x', onLeading: () {}),
        ),
      );
      final size = tester.getSize(
        find.ancestor(
          of: find.byIcon(Icons.arrow_back),
          matching: find.byType(InkWell),
        ),
      );
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });

  group('BottomNav', () {
    testWidgets('shows the four tabs and the Test FAB', (tester) async {
      await tester.pumpWidget(_navHost());
      for (final label in ['Home', 'History', 'Care', 'Settings']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Maps'), findsNothing);
      expect(find.bySemanticsLabel('Start a test'), findsOneWidget);
      expect(find.byIcon(Icons.science_outlined), findsOneWidget);
    });

    testWidgets('the FAB has no visible label', (tester) async {
      await tester.pumpWidget(_navHost());
      expect(find.text('Test'), findsNothing);
    });

    testWidgets('FAB is centred between two tabs on each side and raised', (
      tester,
    ) async {
      await tester.pumpWidget(_navHost());
      final screenCentre = tester.getCenter(find.byType(Scaffold)).dx;
      final fab = find.byKey(const ValueKey('bottom-nav-fab'));
      expect(tester.getCenter(fab).dx, closeTo(screenCentre, 0.5));
      expect(tester.getSize(fab), const Size(48, 48));

      final homeX = tester.getCenter(find.text('Home')).dx;
      final historyX = tester.getCenter(find.text('History')).dx;
      final careX = tester.getCenter(find.text('Care')).dx;
      final settingsX = tester.getCenter(find.text('Settings')).dx;
      expect(homeX, lessThan(historyX));
      expect(historyX, lessThan(screenCentre));
      expect(careX, greaterThan(screenCentre));
      expect(careX, lessThan(settingsX));

      // Raised: the FAB's top sits above the top of the tab labels' bar.
      final barTop = tester
          .getTopLeft(find.byKey(const ValueKey('bottom-nav-bar')))
          .dy;
      final fabTop = tester.getTopLeft(fab).dy;
      expect(fabTop, lessThan(barTop));
      // ...but only slightly, as in ui/main/Home.png (about 3-4 dp).
      expect(barTop - fabTop, lessThanOrEqualTo(6));
    });

    testWidgets('FAB uses the primaryAction fill', (tester) async {
      await tester.pumpWidget(_navHost());
      final box = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('bottom-nav-fab')),
      );
      expect((box.decoration as BoxDecoration).color, AppColors.primaryAction);
    });

    testWidgets('active tab is primary and bold, inactive is navInactive', (
      tester,
    ) async {
      await tester.pumpWidget(_navHost(currentIndex: 1));
      final active = tester.widget<Text>(find.text('History')).style!;
      final inactive = tester.widget<Text>(find.text('Home')).style!;
      expect(active.color, AppColors.primary);
      expect(active.fontWeight, FontWeight.w700);
      expect(inactive.color, AppColors.navInactive);
      expect(inactive.fontWeight, isNot(FontWeight.w700));
      expect(
        tester.widget<Icon>(find.byIcon(Icons.history)).color,
        AppColors.primary,
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.home_outlined)).color,
        AppColors.navInactive,
      );
    });

    testWidgets('tabs report their index (0..3), the FAB reports separately', (
      tester,
    ) async {
      final taps = <int>[];
      var tests = 0;
      await tester.pumpWidget(_navHost(onTab: taps.add, onTest: () => tests++));
      await tester.tap(find.text('Home'));
      await tester.tap(find.text('History'));
      await tester.tap(find.text('Care'));
      await tester.tap(find.text('Settings'));
      expect(taps, [0, 1, 2, 3]);
      expect(tests, 0);

      await tester.tap(find.byKey(const ValueKey('bottom-nav-fab')));
      expect(tests, 1);
      expect(taps, [0, 1, 2, 3]);
    });

    testWidgets('the selected tab is exposed to screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_navHost(currentIndex: 2));
      final data = tester
          .getSemantics(find.bySemanticsLabel('Care'))
          .getSemanticsData();
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      final other = tester
          .getSemantics(find.bySemanticsLabel('Home'))
          .getSemanticsData();
      expect(other.flagsCollection.isSelected, Tristate.isFalse);
      handle.dispose();
    });
  });

  group('PhaseProgress', () {
    /// The colour actually painted (the AnimatedContainer's widget holds
    /// only the target).
    Color? segment(WidgetTester tester, int i) =>
        (tester
                    .widget<DecoratedBox>(
                      find.descendant(
                        of: find.byKey(ValueKey('phase-segment-$i')),
                        matching: find.byType(DecoratedBox),
                      ),
                    )
                    .decoration
                as BoxDecoration)
            .color;

    testWidgets('done segments are primary, todo are surfaceContainerHigh', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const PhaseProgress(done: 2)));
      await tester.pumpAndSettle();
      expect(segment(tester, 0), AppColors.primary);
      expect(segment(tester, 1), AppColors.primary);
      expect(segment(tester, 2), AppColors.surfaceContainerHigh);
    });

    testWidgets('renders three segments by default and reports the step', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const PhaseProgress(done: 1)));
      expect(find.byType(AnimatedContainer), findsNWidgets(3));
      expect(find.bySemanticsLabel('Step 1 of 3'), findsOneWidget);
    });

    testWidgets('advancing animates and reduced motion cuts instantly', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const PhaseProgress(done: 1)));
      await tester.pumpWidget(_host(const PhaseProgress(done: 2)));
      await tester.pump(const Duration(milliseconds: 20));
      // Mid-animation: neither the todo nor the done colour yet.
      expect(segment(tester, 1), isNot(AppColors.primary));
      await tester.pumpAndSettle();
      expect(segment(tester, 1), AppColors.primary);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(const PhaseProgress(done: 3)),
        ),
      );
      await tester.pump();
      expect(segment(tester, 2), AppColors.primary);
    });
  });

  group('CameraViewport', () {
    testWidgets('dark rounded-20 frame with the child inside', (tester) async {
      await tester.pumpWidget(
        _host(const CameraViewport(child: Text('preview'))),
      );
      expect(find.text('preview'), findsOneWidget);
      final clip = tester.widget<ClipRRect>(find.byType(ClipRRect).first);
      expect(clip.borderRadius, BorderRadius.circular(20));
      final dark = tester.widget<ColoredBox>(
        find.byKey(const ValueKey('camera-viewport-backdrop')),
      );
      expect(dark.color.computeLuminance(), lessThan(0.05));
    });

    testWidgets('flash toggle top-left reports taps and reflects state', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          CameraViewport(
            flashOn: false,
            onFlashToggle: () => taps++,
            child: const SizedBox(),
          ),
        ),
      );
      expect(find.byIcon(Icons.flash_off), findsOneWidget);
      final toggle = find.byTooltip('Flash');
      final box = tester.getRect(find.byType(CameraViewport));
      expect(tester.getCenter(toggle).dx, lessThan(box.center.dx));
      expect(tester.getCenter(toggle).dy, lessThan(box.center.dy));
      await tester.tap(toggle);
      expect(taps, 1);

      await tester.pumpWidget(
        _host(
          CameraViewport(
            flashOn: true,
            onFlashToggle: () {},
            child: const SizedBox(),
          ),
        ),
      );
      expect(find.byIcon(Icons.flash_on), findsOneWidget);
    });

    testWidgets(
      'placeholder when there is no preview, no flash without callback',
      (tester) async {
        await tester.pumpWidget(_host(const CameraViewport()));
        expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
        expect(find.byTooltip('Flash'), findsNothing);
      },
    );

    testWidgets('overlay guide can be hidden', (tester) async {
      await tester.pumpWidget(_host(const CameraViewport()));
      expect(find.byKey(const ValueKey('camera-guide')), findsOneWidget);
      await tester.pumpWidget(_host(const CameraViewport(showGuide: false)));
      expect(find.byKey(const ValueKey('camera-guide')), findsNothing);
    });
  });
}
