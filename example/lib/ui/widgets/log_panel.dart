import 'package:example/data/log_store.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Live, filterable console displaying operations, retries, connectivity
/// transitions, and internal `data_layer` logs using `pkg:una` widgets.
class OperationLogPanel extends StatefulWidget {
  const OperationLogPanel({
    super.key,
    required this.logStore,
    this.showHeader = true,
    this.showLeftBorder = true,
  });

  final OperationLogStore logStore;
  final bool showHeader;
  final bool showLeftBorder;

  @override
  State<OperationLogPanel> createState() => _OperationLogPanelState();
}

class _OperationLogPanelState extends State<OperationLogPanel> {
  LogCategory? _selectedCategory;

  Color _colorFor(UnaColorScheme scheme, LogCategory category, bool isError) {
    if (isError) return scheme.destructive;
    return switch (category) {
      LogCategory.operation => scheme.tint,
      LogCategory.retry => scheme.chart2,
      LogCategory.connectivity => scheme.success,
      LogCategory.source => scheme.warning,
      LogCategory.server => scheme.primary,
      LogCategory.dataLayer => scheme.mutedForeground,
    };
  }

  String _formatTime(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final s = t.second.toString().padLeft(2, '0');
    final ms = (t.millisecond ~/ 10).toString().padLeft(2, '0');
    return '$h:$m:$s.$ms';
  }

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.logStore,
      builder: (context, _) {
        final entries = _selectedCategory == null
            ? widget.logStore.entries
            : widget.logStore.entries
                  .where((e) => e.category == _selectedCategory)
                  .toList();

        return DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.card,
            border: widget.showLeftBorder
                ? Border(left: BorderSide(color: scheme.border))
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.showHeader)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
                  child: UnaRow(
                    gap: GapSize.sm,
                    children: [
                      PhosphorIcon(
                        PhosphorIconsRegular.terminal,
                        size: 16,
                        color: scheme.foreground,
                      ),
                      Expanded(
                        child: Text(
                          'Operation & Retry Log (${entries.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.small.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      UnaIconButton.ghost(
                        tooltip: 'Clear log',
                        semanticLabel: 'Clear log',
                        size: UnaButtonSize.sm,
                        icon: const PhosphorIcon(PhosphorIconsRegular.broom),
                        onPressed: widget.logStore.entries.isEmpty
                            ? null
                            : widget.logStore.clear,
                      ),
                    ],
                  ),
                ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                child: UnaRow(
                  gap: GapSize.xs,
                  children: [
                    UnaChip(
                      label: const Text('All'),
                      selected: _selectedCategory == null,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = null),
                    ),
                    for (final cat in LogCategory.values)
                      UnaChip(
                        label: Text(cat.label),
                        selected: _selectedCategory == cat,
                        onSelected: (_) => setState(
                          () => _selectedCategory = _selectedCategory == cat
                              ? null
                              : cat,
                        ),
                      ),
                  ],
                ),
              ),
              const UnaDivider(margin: EdgeInsets.zero),
              Expanded(
                child: entries.isEmpty
                    ? const Center(
                        child: UnaEmpty(
                          title: Text('No log entries yet'),
                          description: Text(
                            'Run an operation or toggle connectivity to watch '
                            'events stream in.',
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const UnaDivider(
                          margin: EdgeInsets.symmetric(vertical: 6),
                        ),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          final color = _colorFor(
                            scheme,
                            entry.category,
                            entry.isError,
                          );
                          return UnaColumn(
                            gap: GapSize.xs,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UnaRow(
                                gap: GapSize.sm,
                                children: [
                                  UnaBadge.outline(
                                    backgroundColor: color.withValues(
                                      alpha: 0.12,
                                    ),
                                    foregroundColor: color,
                                    child: Text(
                                      entry.category.label.toUpperCase(),
                                    ),
                                  ),
                                  Text(
                                    _formatTime(entry.timestamp),
                                    style: TextStyle(
                                      fontFamily: 'JetBrainsMono',
                                      fontSize: theme.textTheme.caption.fontSize,
                                      color: scheme.mutedForeground,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                entry.title,
                                style: theme.textTheme.small.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: entry.isError
                                      ? scheme.destructive
                                      : scheme.foreground,
                                ),
                              ),
                              if (entry.detail != null)
                                Text(
                                  entry.detail!,
                                  style: theme.textTheme.caption.copyWith(
                                    color: scheme.mutedForeground,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
