/// A calendar date without time or time zone.
///
/// Stored as days since 1970-01-01, the same encoding as Kotlin's
/// `LocalDate.toEpochDay()`. Arithmetic on it is immune to daylight-saving
/// shifts, unlike adding `Duration(days: 1)` to a local [DateTime].
class Day implements Comparable<Day> {
  const Day(this.epoch);

  factory Day.of(int year, int month, int day) => Day(
    DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay,
  );

  /// Uses the wall-clock fields of [dateTime], whatever its time zone.
  factory Day.fromDateTime(DateTime dateTime) =>
      Day.of(dateTime.year, dateTime.month, dateTime.day);

  final int epoch;

  DateTime get _utc => DateTime.fromMillisecondsSinceEpoch(
    epoch * Duration.millisecondsPerDay,
    isUtc: true,
  );

  int get year => _utc.year;
  int get month => _utc.month;
  int get dayOfMonth => _utc.day;

  /// ISO weekday: Monday is 1 and Sunday is 7.
  int get weekday => _utc.weekday;

  /// Local midnight at the start of this day.
  DateTime toDateTime() => DateTime(year, month, dayOfMonth);

  Day get next => Day(epoch + 1);
  Day get previous => Day(epoch - 1);

  Day operator +(int days) => Day(epoch + days);
  int operator -(Day other) => epoch - other.epoch;
  bool operator <(Day other) => epoch < other.epoch;
  bool operator <=(Day other) => epoch <= other.epoch;
  bool operator >(Day other) => epoch > other.epoch;
  bool operator >=(Day other) => epoch >= other.epoch;

  @override
  int compareTo(Day other) => epoch.compareTo(other.epoch);

  @override
  bool operator ==(Object other) => other is Day && other.epoch == epoch;

  @override
  int get hashCode => epoch.hashCode;

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-'
      '${dayOfMonth.toString().padLeft(2, '0')}';
}
