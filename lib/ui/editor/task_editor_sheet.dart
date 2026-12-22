import 'package:flutter/material.dart';

import '../../domain/day.dart';
import '../../domain/day_window.dart';
import '../../domain/task.dart';
import '../../domain/task_draft.dart';
import '../../domain/weekdays.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/app_sheet.dart';
import '../common/enable_notifications.dart';
import '../common/feedback.dart';
import '../common/formatting.dart';
import '../icons/icon_picker.dart';
import '../icons/task_icon.dart';
import 'subtask_editor.dart';
import 'weekday_picker.dart';

/// Creates a task of [kind], or edits [task] when given.
///
/// [initialDraft] prefills a new task, for example with a copy.
Future<void> showTaskEditor(
  BuildContext context, {
  TaskKind kind = TaskKind.essential,
  Task? task,
  TaskDraft? initialDraft,
}) => showAppSheet<void>(
  context,
  guarded: true,
  builder: (context) => _TaskEditor(
    taskId: task?.id,
    initial: task != null
        ? TaskDraft.fromTask(task)
        : initialDraft ?? TaskDraft(kind: kind, title: ''),
  ),
);

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.taskId, required this.initial});

  final int? taskId;
  final TaskDraft initial;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late final SubtaskEditorController _subtasks;
  final FocusNode _titleFocus = FocusNode();

  late TaskKind _kind;
  late String? _icon;
  late Day? _startDay;
  late Day? _dueDay;
  late Weekdays _weekdays;
  late Day? _endDay;
  late int? _reminderDays;
  late int? _reminderMinutes;
  late bool _showStreak;
  late DayWindow _window;

  late bool _showSubtasks;
  late bool _showMore;
  late String _savedState;
  bool _triedToSave = false;
  bool _saving = false;
  String? _lastAdded;

  /// The state sits above the theme it builds, so it reads the hue directly.
  ColorScheme get _scheme => AppTheme.ofKind(_kind).colorScheme;

  bool get _isNew => widget.taskId == null;

  @override
  void initState() {
    super.initState();
    final draft = widget.initial;
    _title = TextEditingController(text: draft.title)..addListener(_onTyped);
    _notes = TextEditingController(text: draft.notes)..addListener(_onTyped);
    _subtasks = SubtaskEditorController(draft.subtasks)..addListener(_onTyped);
    _subtasks.pending.addListener(_onTyped);
    _kind = draft.kind;
    _icon = draft.icon;
    _startDay = draft.startDay;
    _dueDay = draft.dueDay;
    _weekdays = draft.weekdays;
    _endDay = draft.endDay;
    _reminderDays = draft.reminderDaysBefore;
    _reminderMinutes = draft.reminderMinutes;
    _showStreak = draft.showStreak;
    _window = draft.window;
    _showSubtasks = draft.subtasks.isNotEmpty;
    _showMore = !_isNew || draft.notes.isNotEmpty;
    _savedState = _describeState();
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _subtasks.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _onTyped() => setState(() {});

  TaskDraft get _draft => TaskDraft(
    kind: _kind,
    title: _title.text,
    icon: _icon,
    notes: _notes.text,
    startDay: _startDay,
    dueDay: _dueDay,
    weekdays: _weekdays,
    endDay: _endDay,
    reminderDaysBefore: _reminderDays,
    reminderMinutes: _reminderMinutes,
    showStreak: _showStreak,
    window: _window,
    subtasks: _subtasks.drafts,
  );

  /// Flat text of everything editable, to detect unsaved changes.
  String _describeState() {
    final draft = _draft;
    return [
      draft.kind.name,
      draft.title,
      draft.icon,
      draft.notes,
      draft.startDay,
      draft.dueDay,
      draft.weekdays.mask,
      draft.endDay,
      draft.reminderDaysBefore,
      draft.reminderMinutes,
      draft.showStreak,
      draft.window,
      for (final subtask in draft.subtasks) '${subtask.id}:${subtask.title}',
    ].join('\n');
  }

  /// Options alone are quick to redo, so an untitled new task closes freely.
  bool get _hasUnsavedChanges =>
      _describeState() != _savedState &&
      (!_isNew ||
          _title.text.trim().isNotEmpty ||
          _notes.text.trim().isNotEmpty ||
          _subtasks.drafts.isNotEmpty);

  /// Saves the task. With [addAnother] the sheet stays open for the next one
  /// and keeps its kind and schedule.
  Future<void> _save({bool addAnother = false}) async {
    final controller = AppScope.read(context);
    final draft = _draft;
    if (_saving) return;
    if (draft.validate(today: controller.today) != null) {
      setState(() => _triedToSave = true);
      if (draft.title.trim().isEmpty) _titleFocus.requestFocus();
      return;
    }
    setState(() => _saving = true);
    if (widget.taskId case final id?) {
      await controller.updateTask(id, draft);
    } else {
      await controller.createTask(draft);
    }
    if (!mounted) return;
    if (!addAnother) {
      Navigator.of(context).pop();
      return;
    }
    _title.clear();
    _notes.clear();
    _subtasks.clear();
    setState(() {
      _icon = null;
      _showSubtasks = false;
      _saving = false;
      _triedToSave = false;
      _lastAdded = draft.title.trim();
      _savedState = _describeState();
    });
    _titleFocus.requestFocus();
  }

  Future<void> _confirmDiscard() async {
    final l10n = context.l10n;
    final navigator = Navigator.of(context);
    final discard = await confirm(
      context,
      title: l10n.editorDiscardTitle,
      body: l10n.editorDiscardBody,
      confirmLabel: l10n.editorDiscard,
      cancelLabel: l10n.editorKeepEditing,
    );
    if (discard && mounted) navigator.pop();
  }

  Future<void> _pickIcon() async {
    final result = await showIconPicker(context, kind: _kind, selected: _icon);
    if (result != null && mounted) setState(() => _icon = result.key);
  }

  Future<Day?> _pickDay(Day? current, {Day? earliest}) async {
    final today = AppScope.read(context).today;
    final first = earliest ?? Day.of(2000, 1, 1);
    var initial = current ?? today;
    if (initial < first) initial = first;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.toDateTime(),
      firstDate: first.toDateTime(),
      lastDate: DateTime(today.year + 50),
    );
    return picked == null ? null : Day.fromDateTime(picked);
  }

  Future<int?> _pickTime(int minutes) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return time == null ? null : time.hour * 60 + time.minute;
  }

  Future<void> _pickWindow({required bool start}) async {
    // A missing bound starts at a full hour near the other one or near now.
    final nextHour = (TimeOfDay.now().hour + 1) * 60;
    final suggested = start
        ? (_window.hasEnd ? _window.end - 60 : nextHour)
        : (_window.hasStart ? _window.start + 60 : nextHour);
    final minutes = await _pickTime(switch (start) {
      true when _window.hasStart => _window.start,
      false when _window.hasEnd => _window.end,
      _ => suggested.clamp(0, 23 * 60),
    });
    if (minutes != null && mounted) _setBound(minutes, start: start);
  }

  void _setBound(int? minutes, {required bool start}) => setState(
    () => _window = DayWindow(
      start: start ? minutes : _window.storedStart,
      end: start ? _window.storedEnd : minutes,
    ),
  );

  Future<void> _pickDueDay() async {
    final day = await _pickDay(_dueDay, earliest: _startDay);
    if (day != null && mounted) setState(() => _dueDay = day);
  }

  String? _errorText() {
    final l10n = context.l10n;
    final error = _draft.validate(today: AppScope.read(context).today);
    return switch (error) {
      null => null,
      DraftError.emptyTitle => _triedToSave ? l10n.editorErrorTitle : null,
      DraftError.noWeekdays => l10n.editorErrorWeekdays,
      DraftError.dueBeforeStart => l10n.editorErrorDue,
      DraftError.endBeforeStart => l10n.editorErrorEnd,
      DraftError.emptyWindow => l10n.windowErrorOrder,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final error = _errorText();

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _confirmDiscard();
      },
      child: Theme(
        data: AppTheme.ofKind(_kind),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.page,
                end: 8,
                top: 8,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _isNew ? l10n.editorNewTitle : l10n.editorEditTitle,
                      style: text.titleSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    tooltip: l10n.close,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildTitleRow(),
                    const SizedBox(height: 12),
                    _buildKinds(),
                    const SizedBox(height: 4),
                    if (_kind.isDaily)
                      WeekdayPicker(
                        value: _weekdays,
                        firstWeekday: AppScope.of(
                          context,
                        ).settings.firstWeekday,
                        onChanged: (value) => setState(() => _weekdays = value),
                      ),
                    if (_kind.isDaily) _buildWindow(),
                    if (_kind == TaskKind.oneTime) _buildDueChips(),
                    if (_showSubtasks) ...[
                      _label(
                        _kind == TaskKind.goal
                            ? l10n.editorStages
                            : l10n.editorSubtasks,
                      ),
                      SubtaskEditor(
                        controller: _subtasks,
                        kind: _kind,
                        autofocus: _isNew && _subtasks.isEmpty,
                      ),
                    ],
                    if (_showMore) ..._buildDetails(),
                    if (!_showSubtasks || !_showMore) _buildExpanders(),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                4,
                AppSpacing.page,
                12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: text.bodySmall?.copyWith(color: AppColors.coral),
                      ),
                    )
                  else if (_lastAdded != null && _title.text.isEmpty)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.editorAdded(_lastAdded!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: _scheme.primary),
                      ),
                    ),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_isNew ? l10n.add : l10n.save),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTitleRow() {
    final l10n = context.l10n;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Tooltip(
          message: l10n.editorIcon,
          child: Material(
            color: _scheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _pickIcon,
              child: SizedBox.square(
                dimension: 50,
                child: Icon(taskIcon(_kind, _icon), color: _scheme.primary),
              ),
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: _title,
            focusNode: _titleFocus,
            autofocus: _isNew,
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.sentences,
            // Enter saves and stays open, which makes a list of tasks quick
            // to type. While editing it only closes the keyboard.
            textInputAction: _isNew
                ? TextInputAction.next
                : TextInputAction.done,
            onEditingComplete: _isNew
                ? () => _save(addAnother: true)
                : _titleFocus.unfocus,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: 17,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: _kind == TaskKind.goal
                  ? l10n.editorGoalHint
                  : l10n.editorTitleHint,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildKinds() => Wrap(
    spacing: 8,
    children: [
      for (final kind in TaskKind.values)
        Theme(
          data: AppTheme.ofKind(kind),
          child: Builder(
            builder: (context) => ChoiceChip(
              avatar: Icon(
                defaultIcon(kind),
                size: 18,
                color: AppColors.ofKind(kind),
              ),
              label: Text(kind.label(context.l10n)),
              selected: _kind == kind,
              onSelected: (_) => setState(() => _kind = kind),
            ),
          ),
        ),
    ],
  );

  /// Like the due date of one-time tasks: nothing is set unless asked for.
  Widget _buildWindow() {
    final l10n = context.l10n;
    Widget bound(int? minutes, {required bool start}) => InputChip(
      showCheckmark: false,
      avatar: Icon(
        Icons.schedule_rounded,
        size: 18,
        color: minutes == null ? AppColors.textSecondary : _scheme.primary,
      ),
      label: Text(switch (minutes) {
        null => start ? l10n.windowAddStart : l10n.windowAddEnd,
        final at =>
          start
              ? l10n.windowFrom(Dates.time(context, at))
              : l10n.windowUntil(Dates.time(context, at)),
      }),
      selected: minutes != null,
      onSelected: (_) => _pickWindow(start: start),
      onDeleted: minutes == null ? null : () => _setBound(null, start: start),
      deleteIcon: const Icon(Icons.close_rounded, size: 18),
      deleteButtonTooltipMessage: start
          ? l10n.windowClearStart
          : l10n.windowClearEnd,
    );
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: Text(l10n.windowUnset),
          selected: _window.isUnset,
          onSelected: (_) => setState(() => _window = const DayWindow()),
        ),
        bound(_window.storedStart, start: true),
        bound(_window.storedEnd, start: false),
      ],
    );
  }

  Widget _buildDueChips() {
    final l10n = context.l10n;
    final today = AppScope.of(context).today;
    final due = _dueDay;
    final isCustom = due != null && due != today && due != today.next;
    void choose(Day? day) => setState(() => _dueDay = day);

    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: Text(l10n.editorNoDate),
          selected: due == null,
          onSelected: (_) => choose(null),
        ),
        ChoiceChip(
          label: Text(l10n.today),
          selected: due == today,
          onSelected: (_) => choose(today),
        ),
        ChoiceChip(
          label: Text(l10n.tomorrow),
          selected: due == today.next,
          onSelected: (_) => choose(today.next),
        ),
        ChoiceChip(
          avatar: Icon(
            Icons.event_rounded,
            size: 18,
            color: isCustom ? _scheme.primary : AppColors.textSecondary,
          ),
          label: Text(
            isCustom
                ? Dates.medium(context, due, today: today)
                : l10n.editorPickDate,
          ),
          selected: isCustom,
          onSelected: (_) => _pickDueDay(),
        ),
      ],
    );
  }

  Widget _buildExpanders() {
    final l10n = context.l10n;
    return Wrap(
      spacing: 4,
      children: [
        if (!_showSubtasks)
          TextButton.icon(
            onPressed: () => setState(() => _showSubtasks = true),
            icon: const Icon(Icons.checklist_rounded, size: 20),
            label: Text(
              _kind == TaskKind.goal ? l10n.editorStages : l10n.editorSubtasks,
            ),
          ),
        if (!_showMore)
          TextButton.icon(
            onPressed: () => setState(() => _showMore = true),
            icon: const Icon(Icons.expand_more_rounded, size: 20),
            label: Text(l10n.editorMore),
          ),
      ],
    );
  }

  Widget _label(String label) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Text(
      label,
      style: Theme.of(
        context,
      ).textTheme.titleSmall?.copyWith(color: AppColors.textSecondary),
    ),
  );

  List<Widget> _buildDetails() {
    final l10n = context.l10n;
    final controller = AppScope.of(context);
    final today = controller.today;

    return [
      if (_kind != TaskKind.goal)
        _OptionRow(
          label: l10n.editorStartDate,
          value: _startDay != null
              ? Dates.medium(context, _startDay!, today: today)
              : _kind.isDaily
              ? l10n.today
              : l10n.editorNoDate,
          onTap: () async {
            final day = await _pickDay(_startDay);
            if (day != null && mounted) setState(() => _startDay = day);
          },
          onClear: _startDay == null || _kind.isDaily
              ? null
              : () => setState(() => _startDay = null),
        ),
      if (_kind.isDaily) ...[
        _OptionRow(
          label: l10n.editorEndDate,
          value: _endDay == null
              ? l10n.editorNoEndDate
              : Dates.medium(context, _endDay!, today: today),
          onTap: () async {
            final day = await _pickDay(_endDay, earliest: _startDay ?? today);
            if (day != null && mounted) setState(() => _endDay = day);
          },
          onClear: _endDay == null
              ? null
              : () => setState(() => _endDay = null),
        ),
        if (controller.settings.showStreaks)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.editorShowStreak),
            value: _showStreak,
            onChanged: (value) => setState(() => _showStreak = value),
          ),
        if (!_isNew && widget.initial.kind.isDaily)
          Text(
            l10n.editorScheduleNote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
      if (_kind == TaskKind.oneTime && _dueDay != null) ..._buildReminder(),
      _label(l10n.editorNotes),
      const SizedBox(height: 6),
      TextField(
        controller: _notes,
        minLines: 2,
        maxLines: 6,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: l10n.editorNotesHint),
      ),
    ];
  }

  List<Widget> _buildReminder() {
    final l10n = context.l10n;
    final settings = AppScope.of(context).settings;
    return [
      _label(l10n.editorReminder),
      Wrap(
        spacing: 8,
        children: [
          for (final days in const [null, 0, 1, 3, 7])
            ChoiceChip(
              label: Text(switch (days) {
                null => l10n.editorNoReminder,
                0 => l10n.editorReminderSameDay,
                7 => l10n.editorReminderWeekBefore,
                _ => l10n.editorReminderDaysBefore(days),
              }),
              selected: _reminderDays == days,
              onSelected: (_) => setState(() => _reminderDays = days),
            ),
        ],
      ),
      if (_reminderDays != null) ...[
        _OptionRow(
          label: l10n.editorReminderTime,
          value: Dates.time(context, _reminderMinutes ?? settings.dueMinutes),
          onTap: () async {
            final minutes = await _pickTime(
              _reminderMinutes ?? settings.dueMinutes,
            );
            if (minutes != null && mounted) {
              setState(() => _reminderMinutes = minutes);
            }
          },
        ),
        if (!settings.notificationsEnabled)
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.editorRemindersOff,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: AppColors.amber),
                ),
              ),
              TextButton(
                onPressed: () => enableNotifications(context),
                child: Text(l10n.enable),
              ),
            ],
          ),
      ],
    ];
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.touch),
      child: Row(
        spacing: 12,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          if (onClear != null)
            IconButton(
              onPressed: onClear,
              tooltip: context.l10n.editorClearDate,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
        ],
      ),
    ),
  );
}
