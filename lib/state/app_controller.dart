import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:sqflite/sqflite.dart';

import '../data/backup_service.dart';
import '../data/settings_repository.dart';
import '../data/task_repository.dart';
import '../domain/day.dart';
import '../domain/day_board.dart';
import '../domain/day_window.dart';
import '../domain/ordering.dart';
import '../domain/recurrence.dart';
import '../domain/settings.dart';
import '../domain/streak.dart';
import '../domain/task.dart';
import '../domain/task_draft.dart';
import '../platform/native_bridge.dart';

/// Reverts the operation that returned it.
typedef Undo = Future<void> Function();

/// Holds the in-memory copy of the database that the UI renders.
///
/// Writes go to the database first and are then read back, so the database
/// stays the only source of truth shared with the native side.
class AppController extends ChangeNotifier with WidgetsBindingObserver {
  AppController({
    required Database database,
    required this.native,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _tasksRepository = TaskRepository(database, clock: clock),
       _settingsRepository = SettingsRepository(database),
       _backupService = BackupService(database, clock: clock);

  final NativeBridge native;
  final DateTime Function() _clock;
  final TaskRepository _tasksRepository;
  final SettingsRepository _settingsRepository;
  final BackupService _backupService;

  late Day _today;
  late AppSettings _settings;
  late DayBoard _board;
  Map<int, Task> _tasks = const {};
  Map<int, Set<int>> _completions = const {};
  final Map<int, Streak> _streaks = {};
  int _changeCounter = 0;
  Timer? _refreshTimer;

  /// When the board changes by itself: at midnight or when the time window of
  /// a task opens or closes.
  late DateTime _nextRefresh;

  Day get today => _today;
  AppSettings get settings => _settings;
  DayBoard get board => _board;

  /// Null when the task was deleted.
  Task? taskById(int id) => _tasks[id];

  bool get hasTasks => _tasks.values.any((task) => !task.isArchived);

  List<Task> get archivedTasks =>
      _tasks.values.where((task) => task.isArchived).toList()
        ..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));

  /// Finished one-time tasks and goals, most recent first.
  List<Task> get completedTasks =>
      _tasks.values
          .where((task) => task.isCompleted && !task.isArchived)
          .toList()
        ..sort((a, b) => b.completedAt!.compareTo(a.completedAt!));

  /// Epoch days on which the task was done or the goal was practiced.
  Set<int> completionsOf(int taskId) => _completions[taskId] ?? const {};

  /// Whether the task counts as done right now. For goals this means that it
  /// was practiced today, not that it is finished.
  bool isDone(Task task) => task.kind == TaskKind.oneTime
      ? task.isCompleted
      : completionsOf(task.id).contains(_today.epoch);

  /// Whether now is before, in or after the time window of a task.
  WindowState windowStateOf(Task task) => task.window.stateAt(_nowMinutes);

  int get _nowMinutes {
    final now = _clock();
    return now.hour * 60 + now.minute;
  }

  /// Zero for anything that is not a daily task.
  Streak streakOf(Task task) {
    final recurrence = task.recurrence;
    if (recurrence == null) return Streak.zero;
    return _streaks[task.id] ??= computeStreak(
      recurrence,
      done: completionsOf(task.id),
      today: _today,
    );
  }

  /// Status of a calendar day of a daily task.
  DayStatus dayStatus(Task task, Day day) => task.recurrence!.statusOf(
    day,
    today: _today,
    done: completionsOf(task.id),
  );

  /// Loads everything. Must complete before the UI is built.
  Future<void> initialize() async {
    await _tasksRepository.purgeDeleted();
    await _reload();
    WidgetsBinding.instance.addObserver(this);
    native.onDataChanged = () => unawaited(_reload());
    native.onDateChanged = () => unawaited(_reload());
    unawaited(native.sync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(_refreshIfStale());
    // Permissions may have changed in the system settings meanwhile.
    unawaited(native.sync());
  }

  Future<void> _refreshIfStale() async {
    final counter = await _tasksRepository.externalChangeCounter();
    if (counter != _changeCounter || !_clock().isBefore(_nextRefresh)) {
      await _reload();
    } else {
      _scheduleRefresh();
    }
  }

  /// Reads tasks and settings, and the completion log of [taskId] or of all
  /// tasks when it is null.
  Future<void> _reload({int? taskId}) async {
    final today = Day.fromDateTime(_clock());
    final counter = await _tasksRepository.externalChangeCounter();
    final settings = await _settingsRepository.load();
    final tasks = await _tasksRepository.loadTasks(today: today);
    final completions = await _tasksRepository.loadCompletions(taskId: taskId);

    _changeCounter = counter;
    _today = today;
    _settings = settings;
    _tasks = {for (final task in tasks) task.id: task};
    _completions = taskId == null
        ? completions
        : {..._completions, taskId: completions[taskId] ?? {}};
    _streaks.clear();
    _publish();
    _scheduleRefresh();
  }

  void _publish() {
    _board = DayBoard.build(
      tasks: _tasks.values,
      completions: _completions,
      today: _today,
      nowMinutes: _nowMinutes,
      settings: _settings,
    );
    notifyListeners();
  }

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    final now = _clock();
    var next = _today.next.toDateTime();
    for (final task in _tasks.values) {
      if (task.isArchived) continue;
      for (final minutes in task.window.boundaries) {
        final moment = DateTime(now.year, now.month, now.day, 0, minutes);
        if (moment.isAfter(now) && moment.isBefore(next)) next = moment;
      }
    }
    _nextRefresh = next;
    _refreshTimer = Timer(
      // The margin guards against timers firing slightly early.
      next.difference(now) + const Duration(seconds: 1),
      () => unawaited(_reloadAndSync()),
    );
  }

  Future<void> _reloadAndSync({int? taskId}) async {
    await _reload(taskId: taskId);
    unawaited(native.sync());
  }

  // Editing.

  Future<int> createTask(TaskDraft draft) async {
    final id = await _tasksRepository.create(draft);
    await _reloadAndSync(taskId: id);
    return id;
  }

  Future<void> updateTask(int id, TaskDraft draft) async {
    await _tasksRepository.update(id, draft);
    await _reloadAndSync(taskId: id);
  }

  Future<Undo> deleteTask(int id) async {
    await _tasksRepository.setDeleted(id, true);
    await _reloadAndSync(taskId: id);
    return () async {
      await _tasksRepository.setDeleted(id, false);
      await _reloadAndSync(taskId: id);
    };
  }

  Future<Undo> setArchived(int id, bool archived) async {
    await _tasksRepository.setArchived(id, archived);
    await _reloadAndSync(taskId: id);
    return () async {
      await _tasksRepository.setArchived(id, !archived);
      await _reloadAndSync(taskId: id);
    };
  }

  Future<void> setPaused(int id, bool paused) async {
    await _tasksRepository.setPaused(id, paused);
    await _reloadAndSync(taskId: id);
  }

  /// Moves a task next to a neighbour in its own section. Reordering one-time
  /// tasks by hand also turns off their sorting by due date.
  Future<void> moveTask(int id, {int? after, int? before}) async {
    final kind = _tasks[id]!.kind;
    final sortedByDue = kind == TaskKind.oneTime && _settings.sortOneTimeByDue;
    final List<Task> section;
    if (sortedByDue) {
      section = [..._board.oneTime, ..._board.upcoming];
    } else {
      section = _tasks.values.where((task) => task.kind == kind).toList()
        ..sort((a, b) {
          final order = a.position.compareTo(b.position);
          return order != 0 ? order : a.id.compareTo(b.id);
        });
    }
    await _tasksRepository.reorder(
      moveInOrder(
        [for (final task in section) task.id],
        id,
        after: after,
        before: before,
      ),
    );
    if (sortedByDue) {
      _settings = _settings.copyWith(sortOneTimeByDue: false);
      await _settingsRepository.save(_settings);
    }
    await _reloadAndSync(taskId: id);
  }

  // Progress.

  Undo _undoProgress(ProgressSnapshot snapshot) => () async {
    await _tasksRepository.restoreProgress(snapshot);
    await _reloadAndSync(taskId: snapshot.taskId);
  };

  /// Marks a daily task for [day] (today by default), or finishes a one-time
  /// task or a goal.
  Future<Undo> setDone(Task task, bool done, {Day? day}) async {
    final snapshot = await _tasksRepository.setDone(
      task.id,
      day: day ?? _today,
      done: done,
    );
    await _reloadAndSync(taskId: task.id);
    return _undoProgress(snapshot);
  }

  /// Records that a goal was practiced on [day], today by default.
  Future<Undo> setPracticed(Task goal, bool practiced, {Day? day}) async {
    final snapshot = await _tasksRepository.setPracticed(
      goal.id,
      day: day ?? _today,
      practiced: practiced,
    );
    await _reloadAndSync(taskId: goal.id);
    return _undoProgress(snapshot);
  }

  Future<Undo> setSubtaskDone(Task task, Subtask subtask, bool done) async {
    final snapshot = await _tasksRepository.setSubtaskDone(
      task.id,
      subtask.id,
      day: _today,
      done: done,
    );
    await _reloadAndSync(taskId: task.id);
    return _undoProgress(snapshot);
  }

  // Settings and backups.

  Future<void> updateSettings(
    AppSettings Function(AppSettings current) change,
  ) async {
    _settings = change(_settings);
    _publish();
    await _settingsRepository.save(_settings);
    unawaited(native.sync());
  }

  Future<String> exportBackup() => _backupService.export();

  Future<void> restoreBackup(Backup backup) async {
    await _backupService.restore(backup);
    await _reloadAndSync();
  }
}

/// Makes the [AppController] available to the widget tree and rebuilds
/// dependents when it changes.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Access without subscribing to changes, for event handlers.
  static AppController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
