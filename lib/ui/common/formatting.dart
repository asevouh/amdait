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
  static String _locale(BuildContext context) =>
      Localizations.localeOf(context).toLanguageTag();

  static String weekday(BuildContext context, Day day) =>
      DateFormat.EEEE(_locale(context)).format(day.toDateTime());

  /// Name of an ISO weekday, where Monday is 1.
  static String weekdayName(BuildContext context, int weekday) =>
      // 2024-01-01 was a Monday.
      Dates.weekday(context, Day.of(2024, 1, 1) + (weekday - 1));

  static String dayMonth(BuildContext context, Day day) =>
      DateFormat('d MMMM', _locale(context)).format(day.toDateTime());

  static String monthYear(BuildContext context, Day day) =>
      DateFormat('MMMM y', _locale(context)).format(day.toDateTime());

  /// Leaves the year out when it is the year of [today].
  static String medium(BuildContext context, Day day, {required Day today}) =>
      day.year == today.year
      ? dayMonth(context, day)
      : DateFormat('d MMMM y', _locale(context)).format(day.toDateTime());

  static String time(BuildContext context, int minutes) => DateFormat.jm(
    _locale(context),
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
