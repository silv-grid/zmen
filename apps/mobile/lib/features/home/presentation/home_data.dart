import '../../../data/models/history_entry.dart';

/// Pure helpers behind `HomePage`, kept apart from the widgets so the date
/// arithmetic can be tested without pumping a screen.

/// "Good Morning," before noon, "Good Afternoon," before 18:00, else evening.
String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good Morning,';
  if (now.hour < 18) return 'Good Afternoon,';
  return 'Good Evening,';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The seven days of [day]'s week, Sunday first, as local midnights.
List<DateTime> weekOf(DateTime day) {
  final d = dateOnly(day);
  // DateTime.weekday: Monday = 1 ... Sunday = 7.
  final sunday = DateTime(d.year, d.month, d.day - (d.weekday % 7));
  return [
    for (var i = 0; i < 7; i++)
      DateTime(sunday.year, sunday.month, sunday.day + i),
  ];
}

/// An entry whose server timestamp has not resolved yet was just written.
DateTime _when(HistoryEntry e, DateTime now) => e.createdAt ?? now;

/// Calendar days since the newest entry, or null with no history.
int? daysSinceLastCheck(List<HistoryEntry> entries, DateTime now) {
  if (entries.isEmpty) return null;
  final newest = entries
      .map((e) => _when(e, now))
      .reduce((a, b) => a.isAfter(b) ? a : b);
  final today = dateOnly(now);
  final then = dateOnly(newest);
  // Date-only subtraction through UTC keeps a DST change from skewing the count.
  return DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(then.year, then.month, then.day)).inDays;
}

/// Local dates on which at least one test was saved.
Set<DateTime> testDays(List<HistoryEntry> entries, DateTime now) => {
  for (final e in entries) dateOnly(_when(e, now)),
};

/// The newest [limit] entries that have a value for [pick], oldest first
/// (the order a trend line reads in). [entries] arrive newest first.
List<HistoryEntry> latestWith(
  List<HistoryEntry> entries,
  double? Function(HistoryEntry) pick, {
  int limit = 5,
}) => [
  for (final e in entries)
    if (pick(e) != null) e,
].take(limit).toList().reversed.toList();
