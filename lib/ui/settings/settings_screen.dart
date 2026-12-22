import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/backup_service.dart';
import '../../domain/day.dart';
import '../../domain/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../common/feedback.dart';
import '../common/formatting.dart';
import '../common/panel.dart';
import 'library_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _allowed = true;
  bool _exact = true;

  /// Guards against opening a second file picker.
  bool _busy = false;

  AppController get _controller => AppScope.read(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The user may have changed either permission in the system settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_checkPermissions());
  }

  Future<void> _checkPermissions() async {
    final native = _controller.native;
    final allowed = await native.areNotificationsAllowed();
    final exact = await native.canScheduleExactAlarms();
    if (!mounted) return;
    setState(() {
      _allowed = allowed;
      _exact = exact;
    });
  }

  Future<void> _update(AppSettings Function(AppSettings) change) =>
      _controller.updateSettings(change);

  Future<void> _setMode(NotificationMode mode) async {
    final controller = _controller;
    await controller.updateSettings((s) => s.copyWith(notificationMode: mode));
    if (mode == NotificationMode.off) return;
    final allowed = await controller.native.requestNotificationPermission();
    if (allowed) unawaited(controller.native.sync());
    if (mounted) setState(() => _allowed = allowed);
  }

  Future<void> _pickTime(
    int minutes,
    AppSettings Function(AppSettings, int) change,
  ) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null || !mounted) return;
    await _update((s) => change(s, picked.hour * 60 + picked.minute));
  }

  Future<void> _export() => _exclusively(() async {
    final controller = _controller;
    final l10n = context.l10n;
    final today = controller.today;
    String two(int value) => '$value'.padLeft(2, '0');
    try {
      final saved = await controller.native.saveTextFile(
        suggestedName:
            'amdait-backup-${today.year}-${two(today.month)}-'
            '${two(today.dayOfMonth)}.json',
        content: await controller.exportBackup(),
      );
      if (saved && mounted) showMessage(context, l10n.backupExported);
    } on Exception {
      if (mounted) showMessage(context, l10n.backupExportFailed);
    }
  });

  Future<void> _import() => _exclusively(() async {
    final controller = _controller;
    final l10n = context.l10n;

    final String? source;
    try {
      source = await controller.native.openTextFile();
    } on Exception {
      if (mounted) showMessage(context, l10n.backupReadFailed);
      return;
    }
    if (source == null || !mounted) return;

    final Backup backup;
    try {
      backup = BackupService.parse(source);
    } on BackupException catch (e) {
      showMessage(context, switch (e.error) {
        BackupError.notABackup => l10n.backupNotABackup,
        BackupError.corrupted => l10n.backupCorrupted,
        BackupError.tooNew => l10n.backupTooNew,
      });
      return;
    }

    final confirmed = await confirm(
      context,
      title: l10n.backupConfirmTitle,
      body: l10n.backupConfirmBody(
        l10n.backupTaskCount(backup.taskCount),
        Dates.medium(
          context,
          Day.fromDateTime(backup.exportedAt.toLocal()),
          today: controller.today,
        ),
      ),
      confirmLabel: l10n.backupReplace,
    );
    if (!confirmed) return;

    try {
      await controller.restoreBackup(backup);
    } on BackupException {
      if (mounted) showMessage(context, l10n.backupCorrupted);
      return;
    } on Exception {
      if (mounted) showMessage(context, l10n.backupRestoreFailed);
      return;
    }
    if (!mounted) return;
    showMessage(context, l10n.backupRestored);
    // The restored settings may have turned notifications on.
    await _checkPermissions();
  });

  Future<void> _exclusively(Future<void> Function() action) async {
    if (_busy) return;
    _busy = true;
    try {
      await action();
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = AppScope.of(context).settings;
    final enabled = settings.notificationsEnabled;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          ..._group(l10n.settingsNotifications, [
            RadioGroup<NotificationMode>(
              groupValue: settings.notificationMode,
              onChanged: (mode) => unawaited(_setMode(mode!)),
              child: Column(
                children: [
                  for (final (mode, title, hint) in [
                    (
                      NotificationMode.normal,
                      l10n.settingsModeNormal,
                      l10n.settingsModeNormalHint,
                    ),
                    (
                      NotificationMode.silent,
                      l10n.settingsModeSilent,
                      l10n.settingsModeSilentHint,
                    ),
                    (
                      NotificationMode.off,
                      l10n.settingsModeOff,
                      l10n.settingsModeOffHint,
                    ),
                  ])
                    RadioListTile<NotificationMode>(
                      value: mode,
                      title: Text(title),
                      subtitle: _Hint(hint),
                    ),
                ],
              ),
            ),
            if (enabled && !_allowed)
              _Note(
                icon: Icons.notifications_off_outlined,
                color: AppColors.coral,
                title: l10n.notificationsBlocked,
                action: l10n.openSettings,
                onPressed: _controller.native.openNotificationSettings,
              ),
            SwitchListTile(
              title: Text(l10n.settingsMorning),
              subtitle: _Hint(l10n.settingsMorningHint),
              value: settings.morningEnabled,
              onChanged: enabled
                  ? (value) => _update((s) => s.copyWith(morningEnabled: value))
                  : null,
            ),
            _ValueRow(
              title: l10n.settingsMorningTime,
              value: Dates.time(context, settings.morningMinutes),
              onTap: enabled && settings.morningEnabled
                  ? () => _pickTime(
                      settings.morningMinutes,
                      (s, minutes) => s.copyWith(morningMinutes: minutes),
                    )
                  : null,
            ),
            _ValueRow(
              title: l10n.settingsDueTime,
              value: Dates.time(context, settings.dueMinutes),
              onTap: enabled
                  ? () => _pickTime(
                      settings.dueMinutes,
                      (s, minutes) => s.copyWith(dueMinutes: minutes),
                    )
                  : null,
            ),
            _Choice<int>(
              title: l10n.settingsSnooze,
              hint: l10n.settingsSnoozeHint,
              selected: settings.snoozeMinutes,
              options: {
                for (final minutes in const [10, 30, 60, 180])
                  minutes: minutes < 60
                      ? l10n.snoozeMinutes(minutes)
                      : l10n.snoozeHours(minutes ~/ 60),
              },
              onSelected: (value) =>
                  _update((s) => s.copyWith(snoozeMinutes: value)),
            ),
            if (enabled && !_exact)
              _Note(
                icon: Icons.schedule_rounded,
                color: AppColors.textSecondary,
                title: l10n.settingsExactTitle,
                body: l10n.settingsExactBody,
                action: l10n.settingsExactAllow,
                onPressed: _controller.native.openExactAlarmSettings,
              ),
          ]),
          ..._group(l10n.settingsDisplay, [
            SwitchListTile(
              title: Text(l10n.settingsQuotes),
              value: settings.showQuotes,
              onChanged: (value) =>
                  _update((s) => s.copyWith(showQuotes: value)),
            ),
            SwitchListTile(
              title: Text(l10n.settingsStreaks),
              value: settings.showStreaks,
              onChanged: (value) =>
                  _update((s) => s.copyWith(showStreaks: value)),
            ),
            SwitchListTile(
              title: Text(l10n.settingsSortByDue),
              value: settings.sortOneTimeByDue,
              onChanged: (value) =>
                  _update((s) => s.copyWith(sortOneTimeByDue: value)),
            ),
            _Choice<CompletedDisplay>(
              title: l10n.settingsCompleted,
              selected: settings.completedDisplay,
              options: {
                CompletedDisplay.inPlace: l10n.settingsCompletedInPlace,
                CompletedDisplay.bottom: l10n.settingsCompletedBottom,
                CompletedDisplay.hidden: l10n.settingsCompletedHidden,
              },
              onSelected: (value) =>
                  _update((s) => s.copyWith(completedDisplay: value)),
            ),
            _Choice<int>(
              title: l10n.settingsFirstWeekday,
              selected: settings.firstWeekday,
              options: {
                for (final day in const [
                  DateTime.saturday,
                  DateTime.sunday,
                  DateTime.monday,
                ])
                  day: Dates.weekdayName(context, day),
              },
              onSelected: (value) =>
                  _update((s) => s.copyWith(firstWeekday: value)),
            ),
          ]),
          ..._group(l10n.settingsTasks, [
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(l10n.libraryTitle),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const LibraryScreen()),
              ),
            ),
          ]),
          ..._group(l10n.backupSection, [
            ListTile(
              leading: const Icon(Icons.file_upload_outlined),
              title: Text(l10n.backupExport),
              subtitle: _Hint(l10n.backupExportHint),
              onTap: _export,
            ),
            ListTile(
              leading: const Icon(Icons.file_download_outlined),
              title: Text(l10n.backupImport),
              subtitle: _Hint(l10n.backupImportHint),
              onTap: _import,
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              4,
              AppSpacing.page,
              0,
            ),
            child: Text(
              l10n.backupLocalNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// A titled panel of related settings.
List<Widget> _group(String title, List<Widget> children) => [
  _GroupTitle(title),
  Panel(
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  ),
];

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpacing.page, 10, AppSpacing.page, 8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodySmall);
}

/// A setting whose current value sits under its title, so that neither gets
/// squeezed at large text sizes.
class _ValueRow extends StatelessWidget {
  const _ValueRow({
    required this.title,
    required this.value,
    required this.onTap,
  });

  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: onTap != null,
    title: Text(title),
    subtitle: Text(
      value,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: onTap != null
            ? Theme.of(context).colorScheme.primary
            : AppColors.textTertiary,
      ),
    ),
    onTap: onTap,
  );
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.selected,
    required this.options,
    required this.onSelected,
    this.hint,
  });

  final String title;
  final T selected;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.page,
      vertical: 8,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyLarge),
        if (hint != null) _Hint(hint!),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            for (final MapEntry(key: value, value: label) in options.entries)
              ChoiceChip(
                label: Text(label),
                selected: value == selected,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) => onSelected(value),
              ),
          ],
        ),
      ],
    ),
  );
}

/// An inline explanation with the one action that resolves it.
class _Note extends StatelessWidget {
  const _Note({
    required this.icon,
    required this.color,
    required this.title,
    required this.action,
    required this.onPressed,
    this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? body;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.page,
        vertical: 8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.bodyMedium),
                if (body != null) _Hint(body!),
                TextButton(
                  onPressed: onPressed,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(AppSpacing.touch, AppSpacing.touch),
                    alignment: AlignmentDirectional.centerStart,
                  ),
                  child: Text(action),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
