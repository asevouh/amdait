import 'package:flutter/material.dart';

import '../../domain/task.dart';
import '../../domain/task_draft.dart';
import '../../theme/app_theme.dart';
import '../common/formatting.dart';

class _Entry {
  _Entry({this.id, String title = ''})
    : text = TextEditingController(text: title);

  final int? id;
  final TextEditingController text;
  final FocusNode focus = FocusNode();

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

/// Holds the editable subtasks of a draft.
class SubtaskEditorController extends ChangeNotifier {
  SubtaskEditorController(List<SubtaskDraft> initial)
    : _entries = [
        for (final subtask in initial)
          _Entry(id: subtask.id, title: subtask.title),
      ];

  final List<_Entry> _entries;

  /// Text typed into the field for a new subtask. It counts as a subtask when
  /// saving, even if it was never confirmed with the enter key.
  final TextEditingController pending = TextEditingController();

  bool get isEmpty => _entries.isEmpty;

  List<SubtaskDraft> get drafts => [
    for (final entry in _entries)
      if (entry.text.text.trim().isNotEmpty)
        SubtaskDraft(id: entry.id, title: entry.text.text.trim()),
    for (final title in _titles(pending.text)) SubtaskDraft(title: title),
  ];

  static Iterable<String> _titles(String text) =>
      text.split('\n').map((line) => line.trim()).where((e) => e.isNotEmpty);

  /// Turns the pending text into subtasks, one for each pasted line.
  void commitPending() {
    _entries.addAll(_titles(pending.text).map((e) => _Entry(title: e)));
    pending.clear();
    notifyListeners();
  }

  void clear() {
    for (final entry in _entries) {
      entry.dispose();
    }
    _entries.clear();
    pending.clear();
    notifyListeners();
  }

  void _remove(_Entry entry) {
    _entries.remove(entry);
    notifyListeners();
    // The field is still mounted until the next frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => entry.dispose());
  }

  void _move(int from, int to) {
    _entries.insert(to > from ? to - 1 : to, _entries.removeAt(from));
    notifyListeners();
  }

  @override
  void dispose() {
    for (final entry in _entries) {
      entry.dispose();
    }
    pending.dispose();
    super.dispose();
  }
}

class SubtaskEditor extends StatefulWidget {
  const SubtaskEditor({
    super.key,
    required this.controller,
    required this.kind,
    this.autofocus = false,
  });

  final SubtaskEditorController controller;
  final TaskKind kind;
  final bool autofocus;

  @override
  State<SubtaskEditor> createState() => _SubtaskEditorState();
}

class _SubtaskEditorState extends State<SubtaskEditor> {
  final FocusNode _pendingFocus = FocusNode();

  static const InputDecoration _plain = InputDecoration(
    filled: false,
    isDense: true,
    contentPadding: EdgeInsets.symmetric(vertical: 12),
    border: InputBorder.none,
  );

  @override
  void dispose() {
    _pendingFocus.dispose();
    super.dispose();
  }

  void _commit() {
    widget.controller.commitPending();
    _pendingFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 1);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final l10n = context.l10n;
      final entries = widget.controller._entries;
      final style = Theme.of(context).textTheme.bodyLarge;
      return Column(
        children: [
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: entries.length,
            onReorder: widget.controller._move,
            proxyDecorator: (child, _, _) => Material(
              color: AppColors.surfaceRaised,
              borderRadius: BorderRadius.circular(AppSpacing.radius),
              child: child,
            ),
            itemBuilder: (context, index) {
              final entry = entries[index];
              return Row(
                key: ObjectKey(entry),
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: Semantics(
                      label: l10n.editorReorderSubtask,
                      child: const SizedBox(
                        width: 36,
                        height: AppSpacing.touch,
                        child: Icon(
                          Icons.drag_indicator_rounded,
                          size: 20,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: entry.text,
                      focusNode: entry.focus,
                      style: style,
                      decoration: _plain,
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => index + 1 < entries.length
                          ? entries[index + 1].focus.requestFocus()
                          : _pendingFocus.requestFocus(),
                    ),
                  ),
                  IconButton(
                    onPressed: () => widget.controller._remove(entry),
                    tooltip: l10n.editorRemoveSubtask,
                    icon: const Icon(Icons.close_rounded, size: 20),
                    color: AppColors.textTertiary,
                  ),
                ],
              );
            },
          ),
          Row(
            children: [
              SizedBox(
                width: 36,
                child: Icon(
                  Icons.add_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: widget.controller.pending,
                  focusNode: _pendingFocus,
                  autofocus: widget.autofocus,
                  style: style,
                  // Several lines are accepted so that a pasted list becomes
                  // several subtasks.
                  minLines: 1,
                  maxLines: 4,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.done,
                  onEditingComplete: _commit,
                  decoration: _plain.copyWith(
                    hintText: widget.kind == TaskKind.goal
                        ? l10n.editorAddStage
                        : l10n.editorAddSubtask,
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
