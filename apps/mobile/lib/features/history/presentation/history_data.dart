import '../../../data/models/history_entry.dart';
import '../../test/domain/who_reference.dart';

/// One calendar day of history entries, newest day first.
class HistoryDay {
  const HistoryDay({
    required this.day,
    required this.isToday,
    required this.entries,
  });

  /// Midnight of the day.
  final DateTime day;
  final bool isToday;

  /// Newest first. Entries without a timestamp yet (the server timestamp of a
  /// just-saved test is pending) come before the dated ones.
  final List<HistoryEntry> entries;
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Groups [entries] by local calendar day, newest day first. An entry with a
/// null `createdAt` is a test saved a moment ago, so it goes under today.
List<HistoryDay> groupByDay(List<HistoryEntry> entries, DateTime now) {
  final today = _dayOf(now);
  final byDay = <DateTime, List<HistoryEntry>>{};
  for (final e in entries) {
    final day = e.createdAt == null ? today : _dayOf(e.createdAt!);
    byDay.putIfAbsent(day, () => []).add(e);
  }
  int newestFirst(HistoryEntry a, HistoryEntry b) {
    if (a.createdAt == null && b.createdAt == null) return 0;
    if (a.createdAt == null) return -1;
    if (b.createdAt == null) return 1;
    return b.createdAt!.compareTo(a.createdAt!);
  }

  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in days)
      HistoryDay(
        day: day,
        isToday: day == today,
        entries: byDay[day]!..sort(newestFirst),
      ),
  ];
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Thu, Oct 1".
String dayLabel(DateTime day) =>
    '${_weekdays[day.weekday - 1]}, ${_months[day.month - 1]} ${day.day}';

/// "9:14 AM". A null timestamp is a test that was just saved.
String timeLabel(DateTime? at) {
  if (at == null) return 'Just now';
  final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${at.hour < 12 ? 'AM' : 'PM'}';
}

/// One decimal: "7.4".
String phLabel(double ph) => ph.toStringAsFixed(1);

/// "42" for a whole number, otherwise one decimal: "42.5". Concentration and
/// the unitless viscosity.
String trimmedNumber(double value) => value == value.roundToDouble()
    ? value.round().toString()
    : value.toStringAsFixed(1);

/// Whether the pH and the concentration are outside the WHO reference, from
/// the stored values only. Both are false until both values are known.
({bool ph, bool concentration}) outliers(HistoryEntry entry) {
  final ph = entry.phLevel;
  final concentration = entry.spermConcentration;
  if (ph == null || concentration == null) {
    return (ph: false, concentration: false);
  }
  final metrics = WhoReference.buildMetrics(
    spermConcentration: concentration,
    phLevel: ph,
  );
  bool abnormal(String parameter) =>
      !metrics.firstWhere((m) => m.parameter == parameter).isNormal;
  return (
    ph: abnormal('pH Level'),
    concentration: abnormal('Sperm Concentration'),
  );
}
