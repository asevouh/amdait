import 'package:sqflite/sqflite.dart';

import '../domain/day.dart';
import '../domain/day_window.dart';
import '../domain/recurrence.dart';
import '../domain/task.dart';
import '../domain/task_draft.dart';
import '../domain/weekdays.dart';

/// Completion state of a task before a change, used to undo that change.
class ProgressSnapshot {
  const ProgressSnapshot({
    required this.taskId,
    required this.day,
    required this.completionAt,
    required this.completedAt,
    required this.doneSubtasks,
  });

  final int taskId;
  final Day day;

  /// Timestamp of the log entry of [day], if there was one.
  final int? completionAt;

  /// Finish timestamp of a one-time task or a goal.
  final int? completedAt;
  final Set<int> doneSubtasks;
}

/// Persists tasks and their completion log.
///
/// Every operation states the target value instead of toggling, so repeating
/// it from the app, the widget or a notification is harmless.
class TaskRepository {
  TaskRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Database _db;
  final DateTime Function() _clock;

  int get _now => _clock().millisecondsSinceEpoch;
  Day get _today => Day.fromDateTime(_clock());

  /// Loads every task that is not deleted, including archived and finished
  /// ones. Subtasks of daily tasks carry their state on [today].
  Future<List<Task>> loadTasks({required Day today}) async {
    final taskRows = await _db.query('tasks', where: 'deleted_at IS NULL');
    final subtaskRows = await _db.rawQuery(
      '''
      SELECT s.id, s.task_id, s.title, s.is_done, c.day IS NOT NULL AS done_today
      FROM subtasks s
      LEFT JOIN subtask_completions c ON c.subtask_id = s.id AND c.day = ?
      WHERE s.deleted_at IS NULL
      ORDER BY s.position, s.id''',
      [today.epoch],
    );
    final subtasks = _groupByTask(subtaskRows);
    final revisions = _groupByTask(await _db.query('schedule_revisions'));
    final pauses = _groupByTask(await _db.query('pauses'));

    return [
      for (final row in taskRows)
        _taskFromRow(
          row,
          subtasks: subtasks[row['id']] ?? const [],
          revisions: revisions[row['id']] ?? const [],
          pauses: pauses[row['id']] ?? const [],
        ),
    ];
  }

  /// Completion days grouped by task, optionally limited to one task.
  Future<Map<int, Set<int>>> loadCompletions({int? taskId}) async {
    final rows = await _db.query(
      'completions',
      columns: ['task_id', 'day'],
      where: taskId == null ? null : 'task_id = ?',
      whereArgs: taskId == null ? null : [taskId],
    );
    final result = <int, Set<int>>{};
    for (final row in rows) {
      (result[row['task_id']! as int] ??= {}).add(row['day']! as int);
    }
    return result;
  }

  /// Changes whenever another connection, such as the widget, writes to the
  /// database.
  Future<int> externalChangeCounter() async =>
      Sqflite.firstIntValue(await _db.rawQuery('PRAGMA data_version'))!;

  Future<int> create(TaskDraft draft) => _db.transaction((txn) async {
    final today = _today;
    final startDay = draft.kind.isDaily
        ? (draft.startDay ?? today)
        : draft.kind == TaskKind.oneTime
        ? draft.startDay
        : null;
    final nextPosition = Sqflite.firstIntValue(
      await txn.rawQuery('SELECT COALESCE(MAX(position), 0) + 1 FROM tasks'),
    )!;
    final id = await txn.insert('tasks', {
      ..._draftColumns(draft, startDay),
      'position': nextPosition,
      'created_at': _now,
      'updated_at': _now,
    });
    if (draft.kind.isDaily) {
      await _insertRevision(txn, id, startDay!, draft);
    }
    await _saveSubtasks(txn, id, draft.subtasks);
    return id;
  });

  Future<void> update(int id, TaskDraft draft) => _db.transaction((txn) async {
    final row = (await txn.query(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    )).single;
    final oldKind = TaskKind.values.byName(row['kind']! as String);
    final today = _today;

    var startDay = switch (draft.kind) {
      TaskKind.essential || TaskKind.flexible => draft.startDay ?? today,
      TaskKind.oneTime => draft.startDay,
      TaskKind.goal => null,
    };
    if (oldKind.isDaily != draft.kind.isDaily) {
      if (draft.kind.isDaily) {
        startDay = await _becomeDaily(txn, id, today, startDay!);
      } else {
        await _leaveDaily(txn, id, today);
      }
    }
    await txn.update(
      'tasks',
      {
        ..._draftColumns(draft, startDay),
        'updated_at': _now,
        if (draft.kind.isDaily) 'completed_at': null,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    if (draft.kind.isDaily) {
      await _reviseSchedule(txn, id, startDay!, today, draft);
      await _coverStartDay(txn, id, startDay);
    }
    await _saveSubtasks(txn, id, draft.subtasks);
  });

  /// Marks a task as done or not done.
  ///
  /// Daily tasks are recorded in the log of [day]; one-time tasks and goals
  /// are finished as a whole. Subtasks follow their parent, except for goals
  /// where the stages keep their own state.
  Future<ProgressSnapshot> setDone(
    int taskId, {
    required Day day,
    required bool done,
  }) => _db.transaction((txn) async {
    final kind = await _kindOf(txn, taskId);
    final before = await _snapshot(txn, taskId, kind, day);
    if (kind.isDaily) {
      await _writeLog(txn, taskId, day, done);
    } else {
      await _writeFinished(txn, taskId, done);
    }
    if (kind != TaskKind.goal) {
      await _writeSubtasks(txn, taskId, kind, day, (_) => done);
    }
    return before;
  });

  /// Records or removes a practice day of a goal.
  Future<ProgressSnapshot> setPracticed(
    int taskId, {
    required Day day,
    required bool practiced,
  }) => _db.transaction((txn) async {
    final before = await _snapshot(txn, taskId, TaskKind.goal, day);
    await _writeLog(txn, taskId, day, practiced);
    return before;
  });

  /// Marks one subtask and brings the parent in line: finishing the last one
  /// completes a daily or one-time task, reopening one reopens it.
  Future<ProgressSnapshot> setSubtaskDone(
    int taskId,
    int subtaskId, {
    required Day day,
    required bool done,
  }) => _db.transaction((txn) async {
    if (done) _checkNotFuture(day);
    final kind = await _kindOf(txn, taskId);
    final before = await _snapshot(txn, taskId, kind, day);
    final doneIds = {...before.doneSubtasks};
    done ? doneIds.add(subtaskId) : doneIds.remove(subtaskId);
    await _writeSubtasks(txn, taskId, kind, day, doneIds.contains);

    if (kind != TaskKind.goal) {
      final allIds = await _activeSubtaskIds(txn, taskId);
      final parentDone = allIds.every(doneIds.contains);
      // Reopening affects the parent; ticking one of several leaves it alone.
      if (parentDone || !done) {
        kind.isDaily
            ? await _writeLog(txn, taskId, day, parentDone)
            : await _writeFinished(txn, taskId, parentDone);
      }
    }
    return before;
  });

  Future<void> restoreProgress(ProgressSnapshot snapshot) =>
      _db.transaction((txn) async {
        final kind = await _kindOf(txn, snapshot.taskId);
        await txn.delete(
          'completions',
          where: 'task_id = ? AND day = ?',
          whereArgs: [snapshot.taskId, snapshot.day.epoch],
        );
        if (snapshot.completionAt != null) {
          await txn.insert('completions', {
            'task_id': snapshot.taskId,
            'day': snapshot.day.epoch,
            'completed_at': snapshot.completionAt,
          });
        }
        await txn.update(
          'tasks',
          {'completed_at': snapshot.completedAt},
          where: 'id = ?',
          whereArgs: [snapshot.taskId],
        );
        await _writeSubtasks(
          txn,
          snapshot.taskId,
          kind,
          snapshot.day,
          snapshot.doneSubtasks.contains,
        );
      });

  Future<void> setArchived(int taskId, bool archived) => _db.update(
    'tasks',
    {'archived_at': archived ? _now : null, 'updated_at': _now},
    where: 'id = ?',
    whereArgs: [taskId],
  );

  /// Hides the task immediately but keeps its rows until [purgeDeleted], so
  /// the deletion can be undone without losing history.
  Future<void> setDeleted(int taskId, bool deleted) => _db.update(
    'tasks',
    {'deleted_at': deleted ? _now : null},
    where: 'id = ?',
    whereArgs: [taskId],
  );

  Future<void> purgeDeleted({Duration olderThan = const Duration(days: 1)}) =>
      _db.delete(
        'tasks',
        where: 'deleted_at IS NOT NULL AND deleted_at <= ?',
        whereArgs: [_now - olderThan.inMilliseconds],
      );

  Future<void> setPaused(int taskId, bool paused) =>
      _db.transaction((txn) async {
        await _resume(txn, taskId, _today);
        if (paused) await _pause(txn, taskId, _today);
      });

  Future<void> reorder(List<int> orderedIds) async {
    final batch = _db.batch();
    for (final (index, id) in orderedIds.indexed) {
      batch.update(
        'tasks',
        {'position': index},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  // Row mapping.

  static Map<int, List<Map<String, Object?>>> _groupByTask(
    List<Map<String, Object?>> rows,
  ) {
    final result = <int, List<Map<String, Object?>>>{};
    for (final row in rows) {
      (result[row['task_id']! as int] ??= []).add(row);
    }
    return result;
  }

  static Day? _day(Object? value) => value == null ? null : Day(value as int);

  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.fromMillisecondsSinceEpoch(value as int);

  static Task _taskFromRow(
    Map<String, Object?> row, {
    required List<Map<String, Object?>> subtasks,
    required List<Map<String, Object?>> revisions,
    required List<Map<String, Object?>> pauses,
  }) {
    final kind = TaskKind.values.byName(row['kind']! as String);
    final startDay = _day(row['start_day']);
    return Task(
      id: row['id']! as int,
      kind: kind,
      title: row['title']! as String,
      icon: row['icon'] as String?,
      notes: row['notes']! as String,
      position: row['position']! as int,
      startDay: startDay,
      dueDay: _day(row['due_day']),
      reminderDaysBefore: row['reminder_days_before'] as int?,
      reminderMinutes: row['reminder_minutes'] as int?,
      showStreak: row['show_streak'] == 1,
      window: DayWindow(
        start: row['window_start'] as int?,
        end: row['window_end'] as int?,
      ),
      createdAt: _time(row['created_at'])!,
      completedAt: _time(row['completed_at']),
      archivedAt: _time(row['archived_at']),
      subtasks: [
        for (final subtask in subtasks)
          Subtask(
            id: subtask['id']! as int,
            title: subtask['title']! as String,
            isDone:
                subtask[kind.isDaily ? 'done_today' : 'is_done']! as int == 1,
          ),
      ],
      recurrence: kind.isDaily
          ? Recurrence(
              startDay: startDay!,
              revisions: [
                for (final revision in revisions)
                  ScheduleRevision(
                    effectiveFrom: _day(revision['effective_day'])!,
                    weekdays: Weekdays(revision['weekdays']! as int),
                    endDay: _day(revision['end_day']),
                  ),
              ],
              pauses: [
                for (final pause in pauses)
                  PausePeriod(
                    start: _day(pause['start_day'])!,
                    end: _day(pause['end_day']),
                  ),
              ],
            )
          : null,
    );
  }

  static Map<String, Object?> _draftColumns(TaskDraft draft, Day? startDay) {
    final hasDue = draft.kind == TaskKind.oneTime && draft.dueDay != null;
    final hasReminder = hasDue && draft.reminderDaysBefore != null;
    return {
      'kind': draft.kind.name,
      'title': draft.title.trim(),
      'icon': draft.icon,
      'notes': draft.notes.trim(),
      'start_day': startDay?.epoch,
      'due_day': hasDue ? draft.dueDay!.epoch : null,
      'reminder_days_before': hasReminder ? draft.reminderDaysBefore : null,
      'reminder_minutes': hasReminder ? draft.reminderMinutes : null,
      'show_streak': draft.showStreak ? 1 : 0,
      'window_start': draft.kind.isDaily ? draft.window.storedStart : null,
      'window_end': draft.kind.isDaily ? draft.window.storedEnd : null,
    };
  }

  // Schedules.

  static Future<void> _insertRevision(
    DatabaseExecutor txn,
    int taskId,
    Day effectiveDay,
    TaskDraft draft,
  ) => txn.insert('schedule_revisions', {
    'task_id': taskId,
    'effective_day': effectiveDay.epoch,
    'weekdays': draft.weekdays.mask,
    'end_day': draft.endDay?.epoch,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  static Future<void> _reviseSchedule(
    DatabaseExecutor txn,
    int taskId,
    Day startDay,
    Day today,
    TaskDraft draft,
  ) async {
    final latest = await txn.query(
      'schedule_revisions',
      where: 'task_id = ?',
      whereArgs: [taskId],
      orderBy: 'effective_day DESC',
      limit: 1,
    );
    if (latest.isNotEmpty &&
        latest.first['weekdays'] == draft.weekdays.mask &&
        latest.first['end_day'] == draft.endDay?.epoch) {
      return;
    }
    final effectiveDay = startDay > today ? startDay : today;
    await txn.delete(
      'schedule_revisions',
      where: 'task_id = ? AND effective_day >= ?',
      whereArgs: [taskId, today.epoch],
    );
    await _insertRevision(txn, taskId, effectiveDay, draft);
  }

  /// Stretches the oldest revision back when the start day moved before it.
  static Future<void> _coverStartDay(
    DatabaseExecutor txn,
    int taskId,
    Day startDay,
  ) => txn.rawUpdate(
    '''
    UPDATE schedule_revisions SET effective_day = ?1
    WHERE task_id = ?2 AND effective_day > ?1 AND effective_day =
      (SELECT MIN(effective_day) FROM schedule_revisions WHERE task_id = ?2)''',
    [startDay.epoch, taskId],
  );

  static Future<void> _pause(DatabaseExecutor txn, int taskId, Day today) =>
      txn.insert('pauses', {'task_id': taskId, 'start_day': today.epoch});

  static Future<void> _resume(
    DatabaseExecutor txn,
    int taskId,
    Day today,
  ) async {
    await txn.delete(
      'pauses',
      where: 'task_id = ? AND end_day IS NULL AND start_day >= ?',
      whereArgs: [taskId, today.epoch],
    );
    await txn.update(
      'pauses',
      {'end_day': today.previous.epoch},
      where: 'task_id = ? AND end_day IS NULL',
      whereArgs: [taskId],
    );
  }

  /// Returns the start day to use. The time spent as another kind is recorded
  /// as a pause so that it never shows up as missed days.
  static Future<Day> _becomeDaily(
    DatabaseExecutor txn,
    int taskId,
    Day today,
    Day requestedStart,
  ) async {
    await txn.rawInsert(
      '''
      INSERT OR IGNORE INTO subtask_completions (subtask_id, day)
      SELECT id, ? FROM subtasks WHERE task_id = ? AND is_done = 1''',
      [today.epoch, taskId],
    );
    final firstDay = Sqflite.firstIntValue(
      await txn.rawQuery(
        'SELECT MIN(effective_day) FROM schedule_revisions WHERE task_id = ?',
        [taskId],
      ),
    );
    if (firstDay != null) {
      await _resume(txn, taskId, today);
      return Day(firstDay);
    }
    return requestedStart < today ? today : requestedStart;
  }

  static Future<void> _leaveDaily(
    DatabaseExecutor txn,
    int taskId,
    Day today,
  ) async {
    await txn.rawUpdate(
      '''
      UPDATE subtasks SET is_done = EXISTS (
        SELECT 1 FROM subtask_completions c
        WHERE c.subtask_id = subtasks.id AND c.day = ?)
      WHERE task_id = ?''',
      [today.epoch, taskId],
    );
    final openPauses = Sqflite.firstIntValue(
      await txn.rawQuery(
        'SELECT COUNT(*) FROM pauses WHERE task_id = ? AND end_day IS NULL',
        [taskId],
      ),
    );
    if (openPauses == 0) await _pause(txn, taskId, today);
  }

  // Subtasks.

  /// Removed subtasks are only flagged, which keeps their past completions.
  Future<void> _saveSubtasks(
    DatabaseExecutor txn,
    int taskId,
    List<SubtaskDraft> drafts,
  ) async {
    final kept = {
      for (final draft in drafts)
        if (draft.title.trim().isNotEmpty) ?draft.id,
    };
    for (final id in await _activeSubtaskIds(txn, taskId)) {
      if (kept.contains(id)) continue;
      await txn.update(
        'subtasks',
        {'deleted_at': _now},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    var position = 0;
    for (final draft in drafts) {
      final title = draft.title.trim();
      if (title.isEmpty) continue;
      final values = {'title': title, 'position': position++};
      if (draft.id == null) {
        await txn.insert('subtasks', {...values, 'task_id': taskId});
      } else {
        await txn.update(
          'subtasks',
          values,
          where: 'id = ? AND task_id = ?',
          whereArgs: [draft.id, taskId],
        );
      }
    }
  }

  static Future<List<int>> _activeSubtaskIds(
    DatabaseExecutor txn,
    int taskId,
  ) async => [
    for (final row in await txn.query(
      'subtasks',
      columns: ['id'],
      where: 'task_id = ? AND deleted_at IS NULL',
      whereArgs: [taskId],
    ))
      row['id']! as int,
  ];

  // Progress.

  static Future<TaskKind> _kindOf(DatabaseExecutor txn, int taskId) async {
    final rows = await txn.query(
      'tasks',
      columns: ['kind'],
      where: 'id = ?',
      whereArgs: [taskId],
    );
    return TaskKind.values.byName(rows.single['kind']! as String);
  }

  static Future<ProgressSnapshot> _snapshot(
    DatabaseExecutor txn,
    int taskId,
    TaskKind kind,
    Day day,
  ) async {
    final log = await txn.query(
      'completions',
      columns: ['completed_at'],
      where: 'task_id = ? AND day = ?',
      whereArgs: [taskId, day.epoch],
    );
    final task = await txn.query(
      'tasks',
      columns: ['completed_at'],
      where: 'id = ?',
      whereArgs: [taskId],
    );
    final doneRows = kind.isDaily
        ? await txn.rawQuery(
            '''
            SELECT s.id FROM subtasks s
            JOIN subtask_completions c ON c.subtask_id = s.id
            WHERE s.task_id = ? AND s.deleted_at IS NULL AND c.day = ?''',
            [taskId, day.epoch],
          )
        : await txn.query(
            'subtasks',
            columns: ['id'],
            where: 'task_id = ? AND deleted_at IS NULL AND is_done = 1',
            whereArgs: [taskId],
          );
    return ProgressSnapshot(
      taskId: taskId,
      day: day,
      completionAt: log.isEmpty ? null : log.single['completed_at']! as int,
      completedAt: task.single['completed_at'] as int?,
      doneSubtasks: {for (final row in doneRows) row['id']! as int},
    );
  }

  void _checkNotFuture(Day day) {
    if (day > _today) {
      throw ArgumentError.value(day, 'day', 'Cannot complete a future day');
    }
  }

  Future<void> _writeLog(
    DatabaseExecutor txn,
    int taskId,
    Day day,
    bool done,
  ) async {
    if (!done) {
      await txn.delete(
        'completions',
        where: 'task_id = ? AND day = ?',
        whereArgs: [taskId, day.epoch],
      );
      return;
    }
    _checkNotFuture(day);
    await txn.insert('completions', {
      'task_id': taskId,
      'day': day.epoch,
      'completed_at': _now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Keeps the original timestamp when the task is already finished.
  Future<void> _writeFinished(
    DatabaseExecutor txn,
    int taskId,
    bool done,
  ) => txn.rawUpdate(
    done
        ? 'UPDATE tasks SET completed_at = COALESCE(completed_at, ?) WHERE id = ?'
        : 'UPDATE tasks SET completed_at = NULL WHERE id = ?',
    [if (done) _now, taskId],
  );

  static Future<void> _writeSubtasks(
    DatabaseExecutor txn,
    int taskId,
    TaskKind kind,
    Day day,
    bool Function(int subtaskId) isDone,
  ) async {
    for (final id in await _activeSubtaskIds(txn, taskId)) {
      final done = isDone(id);
      if (!kind.isDaily) {
        await txn.update(
          'subtasks',
          {'is_done': done ? 1 : 0},
          where: 'id = ?',
          whereArgs: [id],
        );
      } else if (done) {
        await txn.insert('subtask_completions', {
          'subtask_id': id,
          'day': day.epoch,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      } else {
        await txn.delete(
          'subtask_completions',
          where: 'subtask_id = ? AND day = ?',
          whereArgs: [id, day.epoch],
        );
      }
    }
  }
}
