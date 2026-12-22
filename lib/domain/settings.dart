import 'package:flutter/foundation.dart';

enum NotificationMode { normal, silent, off }

enum CompletedDisplay { inPlace, bottom, hidden }

/// User preferences, persisted as text pairs in the `settings` table so that
/// the native notification and widget code can read them.
@immutable
class AppSettings {
  const AppSettings({
    this.notificationMode = NotificationMode.off,
    this.morningEnabled = true,
    this.morningMinutes = 7 * 60,
    this.dueMinutes = 9 * 60,
    this.snoozeMinutes = 60,
    this.showQuotes = true,
    this.showStreaks = true,
    this.completedDisplay = CompletedDisplay.bottom,
    this.firstWeekday = DateTime.sunday,
    this.sortOneTimeByDue = true,
    this.collapsedSections = const {},
    this.reminderInviteDismissed = false,
  });

  factory AppSettings.fromMap(Map<String, String> map) {
    const defaults = AppSettings();
    bool flag(String key, bool fallback) => switch (map[key]) {
      '1' => true,
      '0' => false,
      _ => fallback,
    };
    int number(String key, int fallback, int min, int max) {
      final value = int.tryParse(map[key] ?? '');
      return value == null || value < min || value > max ? fallback : value;
    }

    return AppSettings(
      notificationMode:
          NotificationMode.values.asNameMap()[map[keyNotificationMode]] ??
          defaults.notificationMode,
      morningEnabled: flag(keyMorningEnabled, defaults.morningEnabled),
      morningMinutes: number(
        keyMorningMinutes,
        defaults.morningMinutes,
        0,
        lastMinuteOfDay,
      ),
      dueMinutes: number(
        keyDueMinutes,
        defaults.dueMinutes,
        0,
        lastMinuteOfDay,
      ),
      snoozeMinutes: number(keySnoozeMinutes, defaults.snoozeMinutes, 5, 720),
      showQuotes: flag(keyShowQuotes, defaults.showQuotes),
      showStreaks: flag(keyShowStreaks, defaults.showStreaks),
      completedDisplay:
          CompletedDisplay.values.asNameMap()[map[keyCompletedDisplay]] ??
          defaults.completedDisplay,
      firstWeekday: number(keyFirstWeekday, defaults.firstWeekday, 1, 7),
      sortOneTimeByDue: flag(keySortOneTimeByDue, defaults.sortOneTimeByDue),
      collapsedSections: {
        ...?map[keyCollapsedSections]?.split(',').where((e) => e.isNotEmpty),
      },
      reminderInviteDismissed: flag(
        keyReminderInviteDismissed,
        defaults.reminderInviteDismissed,
      ),
    );
  }

  static const int lastMinuteOfDay = 24 * 60 - 1;

  static const String keyNotificationMode = 'notification_mode';
  static const String keyMorningEnabled = 'morning_enabled';
  static const String keyMorningMinutes = 'morning_minutes';
  static const String keyDueMinutes = 'due_minutes';
  static const String keySnoozeMinutes = 'snooze_minutes';
  static const String keyShowQuotes = 'show_quotes';
  static const String keyShowStreaks = 'show_streaks';
  static const String keyCompletedDisplay = 'completed_display';
  static const String keyFirstWeekday = 'first_weekday';
  static const String keySortOneTimeByDue = 'sort_one_time_by_due';
  static const String keyCollapsedSections = 'collapsed_sections';
  static const String keyReminderInviteDismissed = 'reminder_invite_dismissed';

  final NotificationMode notificationMode;
  final bool morningEnabled;

  /// Minutes after midnight of the daily summary.
  final int morningMinutes;

  /// Default minutes after midnight of due-date reminders.
  final int dueMinutes;

  /// How long the snooze button of a notification postpones it.
  final int snoozeMinutes;
  final bool showQuotes;
  final bool showStreaks;
  final CompletedDisplay completedDisplay;

  /// ISO weekday shown first in calendars and weekday pickers.
  final int firstWeekday;
  final bool sortOneTimeByDue;
  final Set<String> collapsedSections;
  final bool reminderInviteDismissed;

  bool get notificationsEnabled => notificationMode != NotificationMode.off;

  Map<String, String> toMap() {
    String flag(bool value) => value ? '1' : '0';
    return {
      keyNotificationMode: notificationMode.name,
      keyMorningEnabled: flag(morningEnabled),
      keyMorningMinutes: '$morningMinutes',
      keyDueMinutes: '$dueMinutes',
      keySnoozeMinutes: '$snoozeMinutes',
      keyShowQuotes: flag(showQuotes),
      keyShowStreaks: flag(showStreaks),
      keyCompletedDisplay: completedDisplay.name,
      keyFirstWeekday: '$firstWeekday',
      keySortOneTimeByDue: flag(sortOneTimeByDue),
      keyCollapsedSections: collapsedSections.join(','),
      keyReminderInviteDismissed: flag(reminderInviteDismissed),
    };
  }

  AppSettings copyWith({
    NotificationMode? notificationMode,
    bool? morningEnabled,
    int? morningMinutes,
    int? dueMinutes,
    int? snoozeMinutes,
    bool? showQuotes,
    bool? showStreaks,
    CompletedDisplay? completedDisplay,
    int? firstWeekday,
    bool? sortOneTimeByDue,
    Set<String>? collapsedSections,
    bool? reminderInviteDismissed,
  }) => AppSettings(
    notificationMode: notificationMode ?? this.notificationMode,
    morningEnabled: morningEnabled ?? this.morningEnabled,
    morningMinutes: morningMinutes ?? this.morningMinutes,
    dueMinutes: dueMinutes ?? this.dueMinutes,
    snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
    showQuotes: showQuotes ?? this.showQuotes,
    showStreaks: showStreaks ?? this.showStreaks,
    completedDisplay: completedDisplay ?? this.completedDisplay,
    firstWeekday: firstWeekday ?? this.firstWeekday,
    sortOneTimeByDue: sortOneTimeByDue ?? this.sortOneTimeByDue,
    collapsedSections: collapsedSections ?? this.collapsedSections,
    reminderInviteDismissed:
        reminderInviteDismissed ?? this.reminderInviteDismissed,
  );
}
