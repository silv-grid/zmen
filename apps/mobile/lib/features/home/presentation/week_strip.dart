import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import 'home_data.dart';

/// Month and day, then the current week Sunday to Saturday. Past days with a
/// saved test get the red circle, today the filled primary circle with
/// "TODAY" where its weekday letter would be, later days are dimmed.
class WeekStrip extends StatelessWidget {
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

  static String _key(DateTime d) =>
      'day-${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final todayDate = dateOnly(today);
    final week = weekOf(today);

    return Column(
      children: [
        Text(
          '${_months[today.month - 1]} ${today.day}',
          style: AppTypography.button.copyWith(
            fontSize: 13,
            color: AppColors.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            for (var i = 0; i < week.length; i++)
              Expanded(
                child: _DayCell(
                  letter: _letters[i],
                  day: week[i],
                  isToday: week[i] == todayDate,
                  isFuture: week[i].isAfter(todayDate),
                  hasTest: testDays.contains(week[i]),
                  cellKey: _key(week[i]),
                ),
              ),
          ],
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
