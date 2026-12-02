import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/data/models/history_entry.dart';
import 'package:zmen_mobile/features/home/presentation/home_data.dart';

HistoryEntry _entry(String id, DateTime? at, {double? ph, double? conc}) =>
    HistoryEntry(
      id: id,
      title: 'Assessment',
      result: 'Normal',
      resultBadge: 'normal',
      sourceId: id,
      createdAt: at,
      phLevel: ph,
      spermConcentration: conc,
    );

void main() {
  group('greetingFor', () {
    test('morning, afternoon and evening buckets', () {
      expect(greetingFor(DateTime(2026, 10, 1, 0)), 'Good Morning,');
      expect(greetingFor(DateTime(2026, 10, 1, 11, 59)), 'Good Morning,');
      expect(greetingFor(DateTime(2026, 10, 1, 12)), 'Good Afternoon,');
      expect(greetingFor(DateTime(2026, 10, 1, 17, 59)), 'Good Afternoon,');
      expect(greetingFor(DateTime(2026, 10, 1, 18)), 'Good Evening,');
      expect(greetingFor(DateTime(2026, 10, 1, 23, 59)), 'Good Evening,');
    });
  });

  group('weekOf', () {
    test('runs Sunday to Saturday and contains the given day', () {
      // Thursday 1 Oct 2026.
      final week = weekOf(DateTime(2026, 10, 1, 15, 30));
      expect(week.length, 7);
      expect(week.first, DateTime(2026, 9, 27));
      expect(week.last, DateTime(2026, 10, 3));
      expect(week.every((d) => d.hour == 0 && d.minute == 0), isTrue);
    });

    test('a Sunday starts its own week', () {
      expect(weekOf(DateTime(2026, 9, 27)).first, DateTime(2026, 9, 27));
    });
  });

  group('daysSinceLastCheck', () {
    final now = DateTime(2026, 10, 1, 9);

    test('null without history', () {
      expect(daysSinceLastCheck(const [], now), isNull);
    });

    test('counts calendar days from the newest entry', () {
      final entries = [
        _entry('a', DateTime(2026, 9, 27, 23, 59)),
        _entry('b', DateTime(2026, 9, 1)),
      ];
      expect(daysSinceLastCheck(entries, now), 4);
    });

    test('same day is 0', () {
      expect(
        daysSinceLastCheck([_entry('a', DateTime(2026, 10, 1, 0, 1))], now),
        0,
      );
    });

    test('a pending server timestamp counts as just now', () {
      expect(daysSinceLastCheck([_entry('a', null)], now), 0);
    });
  });

  group('testDays', () {
    test('date-only set, pending timestamps count as today', () {
      final now = DateTime(2026, 10, 1, 9);
      final days = testDays([
        _entry('a', DateTime(2026, 9, 27, 8)),
        _entry('b', DateTime(2026, 9, 27, 20)),
        _entry('c', null),
      ], now);
      expect(days, {DateTime(2026, 9, 27), DateTime(2026, 10, 1)});
    });
  });

  group('latestWith', () {
    test(
      'keeps the newest [limit] entries that have the value, oldest first',
      () {
        final entries = [
          _entry('e6', DateTime(2026, 10, 6), ph: 7.6, conc: 30),
          _entry('e5', DateTime(2026, 10, 5), ph: 7.5),
          _entry('e4', DateTime(2026, 10, 4), ph: 7.4, conc: 28),
          _entry('e3', DateTime(2026, 10, 3), ph: 7.3, conc: 26),
          _entry('e2', DateTime(2026, 10, 2), ph: 7.2, conc: 24),
          _entry('e1', DateTime(2026, 10, 1), ph: 7.1, conc: 22),
        ];
        expect(latestWith(entries, (e) => e.phLevel).map((e) => e.id), [
          'e2',
          'e3',
          'e4',
          'e5',
          'e6',
        ]);
        expect(
          latestWith(entries, (e) => e.spermConcentration).map((e) => e.id),
          ['e1', 'e2', 'e3', 'e4', 'e6'],
        );
      },
    );

    test('skips entries without the value', () {
      final entries = [_entry('x', DateTime(2026, 10, 1))];
      expect(latestWith(entries, (e) => e.phLevel), isEmpty);
    });
  });
}
