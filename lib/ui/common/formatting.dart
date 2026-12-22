import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/day.dart';
import '../../domain/task.dart';
import '../../l10n/app_localizations.dart';

extension LocalizedContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// Locale-aware date and time text.
abstract final class Dates {
  /// Counters across the app use Western digits, so dates do as well.
  static DateFormat _pattern(BuildContext context, String pattern) =>
      DateFormat(pattern, Localizations.localeOf(context).toLanguageTag())
        ..useNativeDigits = false;

  static String weekday(BuildContext context, Day day) =>
      _pattern(context, 'EEEE').format(day.toDateTime());

  /// Name of an ISO weekday, where Monday is 1.
  static String weekdayName(BuildContext context, int weekday) =>
      // 2024-01-01 was a Monday.
      Dates.weekday(context, Day.of(2024, 1, 1) + (weekday - 1));

  /// Shortest name of an ISO weekday, a single letter in Arabic.
  static String weekdayInitial(BuildContext context, int weekday) => _pattern(
    context,
    'EEEEE',
  ).format((Day.of(2024, 1, 1) + (weekday - 1)).toDateTime());

  static String dayMonth(BuildContext context, Day day) =>
      _pattern(context, 'd MMMM').format(day.toDateTime());

  static String monthYear(BuildContext context, Day day) =>
      _pattern(context, 'MMMM y').format(day.toDateTime());

  /// Leaves the year out when it is the year of [today].
  static String medium(BuildContext context, Day day, {required Day today}) =>
      day.year == today.year
      ? dayMonth(context, day)
      : _pattern(context, 'd MMMM y').format(day.toDateTime());

  static String time(BuildContext context, int minutes) => _pattern(
    context,
    'jm',
  ).format(DateTime(2024, 1, 1, minutes ~/ 60, minutes % 60));

  /// Relative for nearby days, a date otherwise.
  static String relative(BuildContext context, Day day, {required Day today}) {
    final distance = day - today;
    if (distance >= 0 && distance <= 10) return context.l10n.inDays(distance);
    if (distance < 0 && distance >= -10) return context.l10n.daysAgo(-distance);
    return medium(context, day, today: today);
  }
}

extension TaskKindText on TaskKind {
  String label(AppLocalizations l10n) => switch (this) {
    TaskKind.essential => l10n.kindEssential,
    TaskKind.flexible => l10n.kindFlexible,
    TaskKind.oneTime => l10n.kindOneTime,
    TaskKind.goal => l10n.kindGoal,
  };
}
