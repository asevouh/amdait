import '../../domain/day_board.dart';
import '../../domain/settings.dart';
import '../../domain/task.dart';
import '../../l10n/app_localizations.dart';

/// Collapsible groups of the main screen, in display order.
enum HomeSection {
  essential,
  flexible,
  unscheduled(collapsedByDefault: true),
  oneTime,
  upcoming(collapsedByDefault: true),
  goals;

  const HomeSection({this.collapsedByDefault = false});

  final bool collapsedByDefault;

  /// Kind given to tasks added from this section. Null if it only lists tasks
  /// that belong elsewhere on other days.
  TaskKind? get kind => switch (this) {
    essential => TaskKind.essential,
    flexible => TaskKind.flexible,
    oneTime => TaskKind.oneTime,
    goals => TaskKind.goal,
    unscheduled || upcoming => null,
  };

  bool get isDaily => this == essential || this == flexible;

  List<Task> tasksIn(DayBoard board) => switch (this) {
    essential => board.essential,
    flexible => board.flexible,
    unscheduled => board.unscheduled,
    oneTime => board.oneTime,
    upcoming => board.upcoming,
    goals => board.goals,
  };

  String title(AppLocalizations l10n) => switch (this) {
    essential => l10n.kindEssential,
    flexible => l10n.kindFlexible,
    unscheduled => l10n.sectionUnscheduled,
    oneTime => l10n.sectionOneTime,
    upcoming => l10n.sectionUpcoming,
    goals => l10n.sectionGoals,
  };

  String emptyHint(AppLocalizations l10n) => switch (this) {
    essential => l10n.emptyEssential,
    flexible => l10n.emptyFlexible,
    oneTime => l10n.emptyOneTime,
    goals => l10n.emptyGoals,
    unscheduled || upcoming => '',
  };

  /// The settings store the sections that differ from their default state.
  bool isCollapsed(AppSettings settings) =>
      settings.collapsedSections.contains(name) != collapsedByDefault;

  AppSettings toggle(AppSettings settings) {
    final changed = {...settings.collapsedSections};
    if (!changed.remove(name)) changed.add(name);
    return settings.copyWith(collapsedSections: changed);
  }
}
