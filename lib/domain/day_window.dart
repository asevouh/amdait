enum WindowState { before, open, after }

/// The part of the day in which a daily task is meant to be done, in minutes
/// after midnight. It covers the whole day unless the user narrows it.
class DayWindow {
  /// Bounds that equal the ends of the day are stored as "no bound".
  const DayWindow({int? start, int? end})
    : _start = start == 0 ? null : start,
      _end = end == lastMinute ? null : end;

  static const int lastMinute = 24 * 60 - 1;

  final int? _start;
  final int? _end;

  int get start => _start ?? 0;
  int get end => _end ?? lastMinute;

  /// Column values; null stands for the start or the end of the day.
  int? get storedStart => _start;
  int? get storedEnd => _end;

  bool get isWholeDay => _start == null && _end == null;
  bool get hasStart => _start != null;
  bool get hasEnd => _end != null;
  bool get isValid => start < end;

  WindowState stateAt(int minutes) {
    if (_start != null && minutes < _start) return WindowState.before;
    if (_end != null && minutes >= _end) return WindowState.after;
    return WindowState.open;
  }

  /// Moments of the day at which [stateAt] changes.
  Iterable<int> get boundaries => [?_start, ?_end];

  @override
  bool operator ==(Object other) =>
      other is DayWindow && other._start == _start && other._end == _end;

  @override
  int get hashCode => Object.hash(_start, _end);

  @override
  String toString() => '$start-$end';
}
