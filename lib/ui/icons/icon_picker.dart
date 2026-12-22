import 'package:flutter/material.dart';

import '../../domain/task.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_theme.dart';
import '../common/app_sheet.dart';
import '../common/formatting.dart';
import 'icon_catalog.dart';
import 'task_icon.dart';

/// Lets the user pick an icon for a task of the given [kind].
///
/// Returns null when dismissed. A record with a null key means the default
/// icon was chosen.
Future<({String? key})?> showIconPicker(
  BuildContext context, {
  required TaskKind kind,
  String? selected,
}) => showAppSheet<({String? key})>(
  context,
  builder: (context) => FractionallySizedBox(
    heightFactor: .92,
    child: _IconPicker(kind: kind, selected: selected),
  ),
);

class _IconPicker extends StatefulWidget {
  const _IconPicker({required this.kind, required this.selected});

  final TaskKind kind;
  final String? selected;

  @override
  State<_IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<_IconPicker> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(String? key) => Navigator.pop(context, (key: key));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHandle(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
          child: Semantics(
            header: true,
            child: Text(l10n.iconsTitle, style: theme.textTheme.titleMedium),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.page,
            12,
            AppSpacing.page,
            8,
          ),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.iconsSearch,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: l10n.iconsClearSearch,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(_search.clear),
                    ),
            ),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: _slivers(context),
          ),
        ),
      ],
    );
  }

  List<Widget> _slivers(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    const bottom = SliverToBoxAdapter(child: SizedBox(height: 24));

    if (_search.text.trim().isNotEmpty) {
      final results = searchIcons(_search.text);
      if (results.isEmpty) {
        return [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Icon(Icons.search_off_rounded, size: 32),
                  const SizedBox(height: 12),
                  Text(
                    l10n.iconsNoResults,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    l10n.iconsNoResultsHint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ];
      }
      return [_grid(results), bottom];
    }

    final isDefault = widget.selected == null;
    return [
      SliverToBoxAdapter(
        child: Semantics(
          selected: isDefault,
          child: ListTile(
            minTileHeight: 56,
            leading: Icon(
              taskIcon(widget.kind, null),
              color: isDefault ? Theme.of(context).colorScheme.primary : null,
            ),
            title: Text(l10n.iconsDefault),
            trailing: isDefault
                ? Icon(
                    Icons.check_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  )
                : null,
            onTap: () => _pick(null),
          ),
        ),
      ),
      for (final MapEntry(key: category, value: icons)
          in iconCatalog.entries) ...[
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              16,
              AppSpacing.page,
              8,
            ),
            child: Semantics(
              header: true,
              child: Text(
                _categoryName(l10n, category),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
        _grid(icons),
      ],
      bottom,
    ];
  }

  Widget _grid(List<CatalogIcon> icons) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 64,
        mainAxisSpacing: 4,
        crossAxisSpacing: 4,
      ),
      itemCount: icons.length,
      itemBuilder: (context, index) {
        final icon = icons[index];
        final selected = icon.key == widget.selected;
        return Semantics(
          key: ValueKey('icon-${icon.key}'),
          label: icon.keywords.split(' ').first,
          button: true,
          selected: selected,
          excludeSemantics: true,
          onTap: () => _pick(icon.key),
          child: Material(
            color: selected
                ? Theme.of(context).colorScheme.primaryContainer
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _pick(icon.key),
              child: Icon(
                icon.icon,
                size: 26,
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : AppColors.text,
              ),
            ),
          ),
        );
      },
    ),
  );

  static String _categoryName(AppLocalizations l10n, IconCategory category) =>
      switch (category) {
        IconCategory.worship => l10n.iconsWorship,
        IconCategory.education => l10n.iconsEducation,
        IconCategory.reading => l10n.iconsReading,
        IconCategory.sport => l10n.iconsSport,
        IconCategory.programming => l10n.iconsProgramming,
        IconCategory.health => l10n.iconsHealth,
        IconCategory.work => l10n.iconsWork,
        IconCategory.home => l10n.iconsHome,
        IconCategory.shopping => l10n.iconsShopping,
        IconCategory.personal => l10n.iconsPersonal,
      };
}
