import 'package:amdait/domain/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('survives a round trip through its map form', () {
    const settings = AppSettings(
      notificationMode: NotificationMode.silent,
      morningEnabled: false,
      morningMinutes: 0,
      dueMinutes: AppSettings.lastMinuteOfDay,
      snoozeMinutes: 30,
      showQuotes: false,
      showStreaks: false,
      completedDisplay: CompletedDisplay.hidden,
      firstWeekday: DateTime.saturday,
      sortOneTimeByDue: false,
      collapsedSections: {'goals', 'upcoming'},
      reminderInviteDismissed: true,
    );
    final map = settings.toMap();
    expect(AppSettings.fromMap(map).toMap(), map);
    expect(AppSettings.fromMap(map).collapsedSections, {'goals', 'upcoming'});
  });

  test('uses the defaults for an empty map', () {
    expect(AppSettings.fromMap({}).toMap(), const AppSettings().toMap());
  });

  test('falls back to defaults for garbage enum and number values', () {
    final settings = AppSettings.fromMap({
      AppSettings.keyNotificationMode: 'loud',
      AppSettings.keyCompletedDisplay: '',
      AppSettings.keyMorningMinutes: '1440',
      AppSettings.keyDueMinutes: '-1',
      AppSettings.keyFirstWeekday: 'monday',
      AppSettings.keyCollapsedSections: ',,',
      'unknown': 'value',
    });
    expect(settings.toMap(), const AppSettings().toMap());
  });
}
