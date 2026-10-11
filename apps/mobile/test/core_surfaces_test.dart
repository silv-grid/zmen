import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: Center(child: child)),
);

BoxDecoration _decoration(WidgetTester tester, Finder finder) =>
    tester.widget<DecoratedBox>(finder).decoration as BoxDecoration;

void main() {
  group('AppCard', () {
    testWidgets('is white, radius 24, soft shadow, padding 16', (tester) async {
      await tester.pumpWidget(_host(const AppCard(child: Text('x'))));
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.surfaceContainerLowest);
      expect(box.borderRadius, BorderRadius.circular(24));
      expect(box.boxShadow, AppShadows.card);
      final padding = tester.widget<Padding>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(Padding),
        ),
      );
      expect(padding.padding, const EdgeInsets.all(16));
    });

    testWidgets('still accepts the legacy elevated flag', (tester) async {
      await tester.pumpWidget(
        _host(const AppCard(elevated: true, child: Text('x'))),
      );
      expect(find.text('x'), findsOneWidget);
    });

    testWidgets('onTap makes it tappable', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(AppCard(onTap: () => taps++, child: const Text('tap me'))),
      );
      await tester.tap(find.text('tap me'));
      expect(taps, 1);
    });
  });

  group('IconCircle', () {
    testWidgets('paints the tone colours at the requested size', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const IconCircle(
            icon: Icons.call,
            tone: IconCircleTone.primary,
            size: 48,
          ),
        ),
      );
      expect(tester.getSize(find.byType(IconCircle)), const Size(48, 48));
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(IconCircle),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.shape, BoxShape.circle);
      expect(box.color, AppColors.primaryContainer);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.call)).color,
        AppColors.onPrimaryContainer,
      );
    });

    testWidgets('every tone resolves without error', (tester) async {
      for (final tone in IconCircleTone.values) {
        await tester.pumpWidget(
          _host(IconCircle(icon: Icons.call, tone: tone)),
        );
        expect(find.byIcon(Icons.call), findsOneWidget);
      }
    });
  });

  group('StatusPill', () {
    testWidgets('normal: primaryContainer, check icon, Normal', (tester) async {
      await tester.pumpWidget(_host(const StatusPill(kind: StatusKind.normal)));
      expect(find.text('Normal'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.primaryContainer);
    });

    testWidgets('BPH flagged: errorContainer, warning icon', (tester) async {
      await tester.pumpWidget(
        _host(const StatusPill(kind: StatusKind.bphFlagged)),
      );
      expect(find.text('BPH Flagged'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.errorContainer);
      expect(
        tester.widget<Text>(find.text('BPH Flagged')).style?.color,
        AppColors.onErrorContainer,
      );
    });

    testWidgets('unknown: surfaceContainer, help icon', (tester) async {
      await tester.pumpWidget(
        _host(const StatusPill(kind: StatusKind.unknown)),
      );
      expect(find.text('Unknown'), findsOneWidget);
      expect(find.byIcon(Icons.help_outline), findsOneWidget);
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.surfaceContainer);
    });

    testWidgets('carries its meaning as a semantics label', (tester) async {
      await tester.pumpWidget(
        _host(const StatusPill(kind: StatusKind.bphFlagged)),
      );
      expect(find.bySemanticsLabel('BPH Flagged'), findsWidgets);
    });

    testWidgets('regular size is the default and keeps icon and 13 text', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const StatusPill(kind: StatusKind.normal)));
      expect(
        tester.widget<StatusPill>(find.byType(StatusPill)).size,
        StatusPillSize.regular,
      );
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
      expect(tester.widget<Text>(find.text('Normal')).style?.fontSize, 13);
      expect(
        tester.getSize(find.byType(StatusPill)).height,
        greaterThanOrEqualTo(28),
      );
    });

    testWidgets('default pill padding is pinned: horizontal sm, vertical 6', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const StatusPill(kind: StatusKind.normal)));
      final padding = tester.widget<Padding>(
        find.descendant(
          of: find.byType(StatusPill),
          matching: find.byWidgetPredicate(
            (w) => w is Padding && w.child is Row,
          ),
        ),
      );
      expect(
        padding.padding,
        const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
      );
      expect(tester.widget<Text>(find.text('Normal')).style?.fontSize, 13);
      expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    });

    testWidgets('compact is a smaller text-only tag with the same colours', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const StatusPill(
            kind: StatusKind.normal,
            size: StatusPillSize.compact,
          ),
        ),
      );
      expect(find.text('Normal'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_outline), findsNothing);
      expect(tester.widget<Text>(find.text('Normal')).style?.fontSize, 11);
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(StatusPill),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.primaryContainer);
      expect(tester.getSize(find.byType(StatusPill)).height, lessThan(28));
    });

    testWidgets('label can be overridden', (tester) async {
      await tester.pumpWidget(
        _host(const StatusPill(kind: StatusKind.normal, label: 'Optimal')),
      );
      expect(find.text('Optimal'), findsOneWidget);
    });
  });

  group('AppChip', () {
    testWidgets('selected filter chip: primary fill, white text, check', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(AppChip.filter(label: 'All Nearby', selected: true)),
      );
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('All Nearby')).style?.color,
        AppColors.onPrimary,
      );
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(AppChip),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.primary);
    });

    testWidgets('unselected filter chip: surfaceContainer, no check', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(AppChip.filter(label: 'Urology', selected: false)),
      );
      expect(find.byIcon(Icons.check), findsNothing);
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(AppChip),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.surfaceContainer);
    });

    testWidgets('filter chip reports taps and has a 48dp hit area', (
      tester,
    ) async {
      bool? picked;
      await tester.pumpWidget(
        _host(
          AppChip.filter(
            label: 'Urology',
            selected: false,
            onSelected: (v) => picked = v,
          ),
        ),
      );
      expect(tester.getSize(find.byType(AppChip)).height, 48);
      await tester.tap(find.text('Urology'));
      expect(picked, isTrue);
    });

    testWidgets('tag tones', (tester) async {
      Color? fill(ChipTone tone) {
        return null;
      }

      expect(fill(ChipTone.neutral), isNull);
      final expected = {
        ChipTone.neutral: AppColors.surfaceContainer,
        ChipTone.critical: AppColors.error,
        ChipTone.primary: AppColors.primaryContainer,
        ChipTone.secondary: AppColors.secondaryContainer,
      };
      for (final entry in expected.entries) {
        await tester.pumpWidget(
          _host(AppChip.tag(label: 't', tone: entry.key)),
        );
        final box = _decoration(
          tester,
          find.descendant(
            of: find.byType(AppChip),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(box.color, entry.value, reason: '${entry.key}');
      }
    });

    testWidgets('critical tag uses white text', (tester) async {
      await tester.pumpWidget(
        _host(AppChip.tag(label: 'Critical', tone: ChipTone.critical)),
      );
      expect(
        tester.widget<Text>(find.text('Critical')).style?.color,
        AppColors.onPrimary,
      );
    });
  });

  group('InfoNote and NoteCard', () {
    testWidgets('InfoNote: soft panel, info icon, caption text', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const InfoNote(text: 'Screening only')));
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
      expect(find.text('Screening only'), findsOneWidget);
      final box = _decoration(
        tester,
        find.descendant(
          of: find.byType(InfoNote),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(box.color, AppColors.surfaceContainerLow);
      expect(box.borderRadius, BorderRadius.circular(16));
    });

    testWidgets('InfoNote iconColor overrides the grey icon', (tester) async {
      await tester.pumpWidget(
        _host(
          const InfoNote(text: 'Screening only', iconColor: AppColors.primary),
        ),
      );
      final icon = tester.widget<Icon>(find.byIcon(Icons.info_outline));
      expect(icon.color, AppColors.primary);
    });

    testWidgets('NoteCard still renders its paragraphs through InfoNote', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const NoteCard(paragraphs: ['one', 'two'])),
      );
      expect(find.byType(InfoNote), findsOneWidget);
      expect(find.text('• one'), findsOneWidget);
      expect(find.text('• two'), findsOneWidget);
    });
  });

  group('SectionHeader', () {
    testWidgets('renders an uppercase overline and a trailing action', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SectionHeader(label: 'Care & Services', trailing: Text('All')),
        ),
      );
      expect(find.text('CARE & SERVICES'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('CARE & SERVICES')).style?.color,
        AppColors.onSurfaceVariant,
      );
    });
  });

  group('MetricRow', () {
    testWidgets('icon, label, value and unit', (tester) async {
      await tester.pumpWidget(
        _host(
          const MetricRow(
            icon: Icons.science_outlined,
            label: 'pH Level',
            value: '7.4',
          ),
        ),
      );
      expect(find.text('pH Level'), findsOneWidget);
      expect(find.text('7.4'), findsOneWidget);

      await tester.pumpWidget(
        _host(
          const MetricRow(
            icon: Icons.bubble_chart,
            label: 'Sperm count',
            value: '42',
            unit: 'M/mL',
          ),
        ),
      );
      expect(find.textContaining('M/mL', findRichText: true), findsOneWidget);
    });

    testWidgets('muted value renders italic (Not recorded)', (tester) async {
      await tester.pumpWidget(
        _host(
          const MetricRow(
            icon: Icons.water_drop_outlined,
            label: 'Viscosity',
            value: 'Not recorded',
            muted: true,
          ),
        ),
      );
      final style = tester.widget<Text>(find.text('Not recorded')).style;
      expect(style?.fontStyle, FontStyle.italic);
    });

    testWidgets('outlier tints the icon with the error colour', (tester) async {
      await tester.pumpWidget(
        _host(
          const MetricRow(
            icon: Icons.science_outlined,
            label: 'pH Level',
            value: '8.1',
            outlier: true,
          ),
        ),
      );
      expect(
        tester.widget<Icon>(find.byIcon(Icons.science_outlined)).color,
        AppColors.error,
      );
      expect(
        tester.widget<Text>(find.text('8.1')).style?.color,
        AppColors.onSurface,
      );
    });
  });

  group('SettingsRow', () {
    testWidgets('navigation row: title, subtitle, chevron, tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          SettingsRow(
            icon: Icons.call,
            title: 'Call a Doctor',
            subtitle: 'Direct line',
            onTap: () => taps++,
          ),
        ),
      );
      expect(find.text('Call a Doctor'), findsOneWidget);
      expect(find.text('Direct line'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      expect(find.byType(IconCircle), findsOneWidget);
      await tester.tap(find.text('Call a Doctor'));
      expect(taps, 1);
    });

    testWidgets('toggle row: switch, no chevron, reports changes', (
      tester,
    ) async {
      bool? value;
      await tester.pumpWidget(
        _host(
          SettingsRow.toggle(
            icon: Icons.notifications_none,
            title: 'Reminders',
            value: false,
            onChanged: (v) => value = v,
          ),
        ),
      );
      expect(find.byType(Switch), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);
      await tester.tap(find.byType(Switch));
      expect(value, isTrue);
    });

    testWidgets('has a minimum height of 56', (tester) async {
      await tester.pumpWidget(
        _host(SettingsRow(icon: Icons.call, title: 'Short', onTap: () {})),
      );
      expect(
        tester.getSize(find.byType(SettingsRow)).height,
        greaterThanOrEqualTo(56),
      );
    });
  });
}
