import 'dart:convert';
import 'dart:io';

import 'package:amdait/domain/day.dart';
import 'package:amdait/domain/recurrence.dart';
import 'package:amdait/domain/weekdays.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cases shared with the native implementation of the recurrence rules.
void main() {
  final file = File('test/fixtures/recurrence_cases.json');
  if (!file.existsSync()) {
    test('shared recurrence fixture exists', () {
      fail('${file.path} is missing');
    });
    return;
  }

  Day day(Object? text) {
    final date = DateTime.parse(text! as String);
    return Day.of(date.year, date.month, date.day);
  }

  Day? optionalDay(Object? text) => text == null ? null : day(text);

  final cases = (jsonDecode(file.readAsStringSync()) as List<dynamic>)
      .cast<Map<String, dynamic>>();

  test('the fixture is not empty', () => expect(cases, isNotEmpty));

  for (final entry in cases) {
    test('${entry['name']}', () {
      final recurrence = Recurrence(
        startDay: day(entry['startDay']),
        revisions: [
          for (final revision in entry['revisions'] as List<dynamic>)
            ScheduleRevision(
              effectiveFrom: day(revision['effectiveDay']),
              weekdays: Weekdays(revision['weekdays'] as int),
              endDay: optionalDay(revision['endDay']),
            ),
        ],
        pauses: [
          for (final pause in entry['pauses'] as List<dynamic>)
            PausePeriod(
              start: day(pause['start']),
              end: optionalDay(pause['end']),
            ),
        ],
      );
      for (final expectation in entry['expectations'] as List<dynamic>) {
        expect(
          recurrence.isDueOn(day(expectation['day'])),
          expectation['due'],
          reason: 'on ${expectation['day']}',
        );
      }
    });
  }
}
