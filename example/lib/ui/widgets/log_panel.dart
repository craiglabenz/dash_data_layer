import 'package:example/data/log_store.dart';
import 'package:flutter/material.dart';

/// Live, filterable console displaying operations, retries, connectivity
/// transitions, and internal `data_layer` logs.
class OperationLogPanel extends StatefulWidget {
  const OperationLogPanel({
    super.key,
    required this.logStore,
  });

  final OperationLogStore logStore;

  @override
  State<OperationLogPanel> createState() => _OperationLogPanelState();
}

class _OperationLogPanelState extends State<OperationLogPanel> {
  LogCategory? _selectedCategory;

  Color _colorFor(LogCategory category, bool isError) {
    if (isError) return Colors.redAccent;
    return switch (category) {
      LogCategory.operation => Colors.blue,
      LogCategory.retry => Colors.purple,
      LogCategory.connectivity => Colors.teal,
      LogCategory.source => Colors.amber.shade800,
      LogCategory.server => Colors.indigo,
      LogCategory.dataLayer => Colors.blueGrey,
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
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.logStore,
      builder: (context, _) {
        final entries = _selectedCategory == null
            ? widget.logStore.entries
            : widget.logStore.entries
                  .where((e) => e.category == _selectedCategory)
                  .toList();

        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLowest,
            border: Border(
              left: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
                child: Row(
                  children: [
                    const Icon(Icons.terminal, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Operation & Retry Log (${entries.length})',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Clear log',
                      icon: const Icon(Icons.clear_all, size: 18),
                      onPressed: widget.logStore.entries.isEmpty
                          ? null
                          : widget.logStore.clear,
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    FilterChip(
                      label: const Text('All'),
                      selected: _selectedCategory == null,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = null),
                      visualDensity: VisualDensity.compact,
                    ),
                    const SizedBox(width: 6),
                    ...LogCategory.values.map(
                      (cat) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(cat.label),
                          selected: _selectedCategory == cat,
                          onSelected: (_) => setState(
                            () => _selectedCategory = _selectedCategory == cat
                                ? null
                                : cat,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 12),
              Expanded(
                child: entries.isEmpty
                    ? const Center(
                        child: Text('No log entries yet.'),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const Divider(height: 8),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          final color = _colorFor(
                            entry.category,
                            entry.isError,
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                    child: Text(
                                      entry.category.label.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _formatTime(entry.timestamp),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontFamily: 'monospace',
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                entry.title,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: entry.isError
                                      ? Colors.redAccent
                                      : null,
                                ),
                              ),
                              if (entry.detail != null)
                                Text(
                                  entry.detail!,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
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
