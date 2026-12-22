import 'package:amdait/domain/day_window.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a window opens at its start and closes at its end', () {
    const window = DayWindow(start: 16 * 60, end: 18 * 60);
    expect(window.stateAt(15 * 60 + 59), WindowState.before);
    expect(window.stateAt(16 * 60), WindowState.open);
    expect(window.stateAt(17 * 60 + 59), WindowState.open);
    expect(window.stateAt(18 * 60), WindowState.after);
    expect(window.boundaries, [16 * 60, 18 * 60]);
  });

  test('the ends of the day are no bounds', () {
    const window = DayWindow(start: 0, end: DayWindow.lastMinute);
    expect(window, const DayWindow());
    expect(window.isWholeDay, isTrue);
    expect(window.stateAt(DayWindow.lastMinute), WindowState.open);
    expect(window.boundaries, isEmpty);
  });

  test('the end has to come after the start', () {
    expect(const DayWindow(start: 600, end: 601).isValid, isTrue);
    expect(const DayWindow(start: 600, end: 600).isValid, isFalse);
    expect(const DayWindow(start: 600, end: 300).isValid, isFalse);
  });
}
