import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import 'home_data.dart';

/// Month and day, then one week Sunday to Saturday. Swiping right moves to
/// earlier weeks, back to the week of the oldest test day; there is nothing
/// later than the current week. Past days with a saved test get the red
/// circle, today the filled primary circle with "TODAY" where its weekday
/// letter would be, later days are dimmed.
///
/// The label is today's date on the current week and the visible week's range
/// ("Oct 5 - 11", "Sep 28 - Oct 4") on an earlier one. There are no visible
/// arrows (the PNG has none); screen readers get the week as a label and move
/// with the scroll actions.
class WeekStrip extends StatefulWidget {
  const WeekStrip({super.key, required this.today, required this.testDays});

  final DateTime today;
  final Set<DateTime> testDays;

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _letters = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  static String _short(DateTime d) => _months[d.month - 1].substring(0, 3);

  static String _key(DateTime d) =>
      'day-${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  State<WeekStrip> createState() => _WeekStripState();
}

class _WeekStripState extends State<WeekStrip> {
  final _controller = PageController();

  /// 0 is the current week, n the week n weeks earlier.
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The Sunday-start week [back] weeks before today's.
  List<DateTime> _week(int back) {
    final first = weekOf(widget.today).first;
    return weekOf(DateTime(first.year, first.month, first.day - 7 * back));
  }

  /// Weeks between today's week and the week of the oldest test day.
  int get _weeksBack {
    if (widget.testDays.isEmpty) return 0;
    final oldest = widget.testDays.reduce((a, b) => a.isBefore(b) ? a : b);
    final from = weekOf(oldest).first;
    final to = weekOf(widget.today).first;
    // Through UTC so a DST change cannot skew the day count.
    final days = DateTime.utc(
      to.year,
      to.month,
      to.day,
    ).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
    return days <= 0 ? 0 : days ~/ 7;
  }

  String _label(List<DateTime> week) {
    if (_page == 0) {
      return '${WeekStrip._months[widget.today.month - 1]} ${widget.today.day}';
    }
    final first = week.first;
    final last = week.last;
    return first.month == last.month
        ? '${WeekStrip._short(first)} ${first.day} - ${last.day}'
        : '${WeekStrip._short(first)} ${first.day} - '
              '${WeekStrip._short(last)} ${last.day}';
  }

  String _semanticsLabel(List<DateTime> week) {
    if (_page == 0) return 'This week';
    final n = week.where(widget.testDays.contains).length;
    final tests = n == 0
        ? 'no test days'
        : n == 1
        ? '1 test day'
        : '$n test days';
    return 'Week of ${WeekStrip._months[week.first.month - 1]} '
        '${week.first.day}, $tests';
  }

  Widget _weekRow(List<DateTime> week, DateTime todayDate) {
    return Row(
      children: [
        for (var i = 0; i < week.length; i++)
          Expanded(
            child: _DayCell(
              letter: WeekStrip._letters[i],
              day: week[i],
              isToday: week[i] == todayDate,
              isFuture: week[i].isAfter(todayDate),
              hasTest: widget.testDays.contains(week[i]),
              cellKey: WeekStrip._key(week[i]),
            ),
          ),
      ],
    );
  }

  /// The tallest a day cell gets: the 16 px label row at the default text
  /// size (the PNG), taller with large text, plus the 4 px gap and the 32 px
  /// circle. A PageView needs a fixed height, so it is measured here.
  double _rowHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(13) <= 14) return 16 + 4 + 32;
    final base = DefaultTextStyle.of(context).style;
    var label = 0.0;
    for (final style in [
      AppTypography.button.copyWith(fontSize: 13),
      AppTypography.overline.copyWith(fontSize: 10),
    ]) {
      final painter = TextPainter(
        text: TextSpan(text: 'TODAY', style: base.merge(style)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      if (painter.height > label) label = painter.height;
    }
    return label + 4 + 32;
  }

  void _go(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final todayDate = dateOnly(widget.today);
    final weeksBack = _weeksBack;
    final visible = _week(_page);

    return Column(
      children: [
        Text(
          _label(visible),
          style: AppTypography.button.copyWith(
            fontSize: 13,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          container: true,
          label: _semanticsLabel(visible),
          // Right reveals earlier weeks, left later ones.
          onScrollRight: _page < weeksBack ? () => _go(_page + 1) : null,
          onScrollLeft: _page > 0 ? () => _go(_page - 1) : null,
          child: SizedBox(
            height: _rowHeight(context),
            child: PageView.builder(
              controller: _controller,
              reverse: true,
              itemCount: weeksBack + 1,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, back) => _weekRow(_week(back), todayDate),
            ),
          ),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.letter,
    required this.day,
    required this.isToday,
    required this.isFuture,
    required this.hasTest,
    required this.cellKey,
  });

  final String letter;
  final DateTime day;
  final bool isToday;
  final bool isFuture;
  final bool hasTest;
  final String cellKey;

  @override
  Widget build(BuildContext context) {
    final zmen = context.zmen;
    final faded = AppColors.onSurfaceVariant.withValues(alpha: 0.4);

    final Color? fill = isToday
        ? zmen.primaryAction
        : hasTest
        ? zmen.calendarPast
        : null;
    final numberColor = fill != null
        ? Colors.white
        : isFuture
        ? faded
        : AppColors.onSurface;

    final largeText = MediaQuery.textScalerOf(context).scale(13) > 14;
    final label = Text(
      isToday ? 'TODAY' : letter,
      maxLines: 1,
      softWrap: false,
      style: isToday
          ? AppTypography.overline.copyWith(
              fontSize: 10,
              color: zmen.primaryAction,
            )
          : AppTypography.button.copyWith(
              fontSize: 13,
              color: isFuture ? faded : AppColors.onSurface,
            ),
    );

    return Semantics(
      label:
          '${day.day}${hasTest ? ', test taken' : ''}'
          '${isToday ? ', today' : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          // Fixed 16 px at the default text size (the PNG). Large text lets
          // the row grow instead of clipping the letter, and TODAY scales
          // down to fit its cell instead of wrapping mid-word.
          SizedBox(
            height: largeText ? null : 16,
            child: largeText
                ? FittedBox(fit: BoxFit.scaleDown, child: label)
                : label,
          ),
          const SizedBox(height: 4),
          Container(
            key: Key(cellKey),
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: fill == null
                ? null
                : BoxDecoration(color: fill, shape: BoxShape.circle),
            child: Text(
              '${day.day}',
              style: AppTypography.button.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: numberColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
