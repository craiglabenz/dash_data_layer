import 'package:example/data/searchable_sources.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/widgets/game_form.dart';
import 'package:example/ui/widgets/ttl_indicator.dart';
import 'package:flutter/material.dart';

/// Independent, browsable content viewer for a single [Source] layer
/// (L1 Memory, L2 Hive, or L3 Simulated Server).
class SourceViewer extends StatefulWidget {
  const SourceViewer({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.items,
    required this.memoryItemsById,
    required this.hiveItemsById,
    required this.serverItems,
    required this.isServer,
    required this.now,
    required this.onSearchByTitle,
    this.ttlEntries = const {},
    this.onClear,
    this.onAddServerRecord,
    this.onUpdateServerRecord,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<VideoGame> items;
  final Map<String, VideoGame> memoryItemsById;
  final Map<String, VideoGame> hiveItemsById;
  final List<VideoGame> serverItems;
  final bool isServer;
  final DateTime now;
  final Future<List<VideoGame>> Function(String query) onSearchByTitle;
  final Map<String, CacheTtlEntry> ttlEntries;
  final VoidCallback? onClear;
  final Future<void> Function(VideoGame game)? onAddServerRecord;
  final Future<void> Function(VideoGame game)? onUpdateServerRecord;

  @override
  State<SourceViewer> createState() => _SourceViewerState();
}

class _SourceViewerState extends State<SourceViewer> {
  final _searchController = TextEditingController();
  List<VideoGame>? _filteredItems;

  @override
  void didUpdateWidget(covariant SourceViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_searchController.text.trim().isNotEmpty &&
        oldWidget.items != widget.items) {
      _runSearch(_searchController.text);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _filteredItems = null);
      return;
    }
    final results = await widget.onSearchByTitle(query);
    if (mounted) {
      setState(() => _filteredItems = results);
    }
  }

  Future<void> _openEditServerDialog(VideoGame game) async {
    if (widget.onUpdateServerRecord == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        title: Text('Edit "${game.title}" on Simulated Server'),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Modifying this record directly on the server simulates '
                'another client changing remote state. Local L1/L2 caches '
                'will hold the stale version until refreshed or TTL expires.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              GameForm(
                initialGame: game,
                submitLabel: 'Update on Server DB',
                onSubmit: (updated) async {
                  await widget.onUpdateServerRecord!(updated);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final displayedItems = _filteredItems ?? widget.items;
    final presentIds = widget.items.map((g) => g.id).whereType<String>().toSet();
    final missingFromThisSource = widget.isServer
        ? const <VideoGame>[]
        : widget.serverItems.where((g) => !presentIds.contains(g.id)).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header banner
        Card(
          color: widget.accentColor.withValues(alpha: 0.08),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: BorderSide(color: widget.accentColor.withValues(alpha: 0.3)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: widget.accentColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Icon(widget.icon, color: widget.accentColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(widget.subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                _StatPill(
                  label: '${widget.items.length} stored',
                  color: widget.accentColor,
                ),
                if (!widget.isServer) ...[
                  const SizedBox(width: 8),
                  _StatPill(
                    label: '${missingFromThisSource.length} not cached',
                    color: Colors.orange,
                  ),
                ],
                if (widget.onClear != null) ...[
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: widget.items.isEmpty ? null : widget.onClear,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                    label: const Text('Clear Cache'),
                  ),
                ],
              ],
            ),
          ),
        ),

        // Server-only form to simulate another client saving new records
        if (widget.isServer && widget.onAddServerRecord != null) ...[
          const SizedBox(height: 14),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        color: widget.accentColor,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Simulate Another Client Adding a Server Record',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Writes directly to the simulated remote database without '
                    'touching L1 Memory or L2 Hive. You can also click "Edit '
                    'on Server" on any existing card below to make local '
                    'caches stale.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  GameForm(
                    submitLabel: 'Add to Server DB',
                    onSubmit: widget.onAddServerRecord!,
                  ),
                ],
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Source-level title search bar (uses source.searchByTitle)
        Row(
          children: [
            Expanded(
              child: Text(
                widget.isServer
                    ? 'All Records on Simulated Server (${displayedItems.length}/${widget.items.length})'
                    : 'Currently Cached in ${widget.title} (${displayedItems.length}/${widget.items.length})',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            SizedBox(
              width: 240,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search this source by title...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            _runSearch('');
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: _runSearch,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (displayedItems.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.4,
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  _searchController.text.trim().isNotEmpty
                      ? 'No records in this source match "${_searchController.text.trim()}".'
                      : 'No records cached in this source yet. Load data in the '
                            'Client App tab to see write-through caching in action!',
                ),
              ),
            ),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: displayedItems.map((game) {
              final memCopy = widget.memoryItemsById[game.id];
              final hiveCopy = widget.hiveItemsById[game.id];
              final inMem = memCopy != null;
              final inHive = hiveCopy != null;
              final serverOnly = widget.isServer && !inMem && !inHive;
              final staleLocally =
                  widget.isServer &&
                  ((inMem && memCopy != game) || (inHive && hiveCopy != game));
              return _SourceRecordCard(
                game: game,
                ttlEntry: widget.isServer ? null : widget.ttlEntries[game.id],
                now: widget.now,
                onEdit: widget.isServer && widget.onUpdateServerRecord != null
                    ? () => _openEditServerDialog(game)
                    : null,
                badges: [
                  if (serverOnly)
                    const _Badge('Server Only', Colors.deepOrange),
                  if (staleLocally)
                    const _Badge('Stale Locally', Colors.redAccent),
                  if (widget.isServer && inMem)
                    const _Badge('In L1 Memory', Colors.teal),
                  if (widget.isServer && inHive)
                    const _Badge('In L2 Hive', Colors.indigo),
                ],
              );
            }).toList(),
          ),

        // Missing from local cache section (for local sources only)
        if (!widget.isServer && missingFromThisSource.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'On Server, Missing from ${widget.title} (${missingFromThisSource.length})',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.orange.shade800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: missingFromThisSource.map((game) {
              return Chip(
                avatar: Text(game.emoji),
                label: Text('${game.title} (${game.id})'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                ),
                backgroundColor: Colors.orange.withValues(alpha: 0.08),
                side: BorderSide(color: Colors.orange.withValues(alpha: 0.3)),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _Badge {
  const _Badge(this.label, this.color);
  final String label;
  final Color color;
}

class _SourceRecordCard extends StatelessWidget {
  const _SourceRecordCard({
    required this.game,
    required this.badges,
    required this.now,
    this.ttlEntry,
    this.onEdit,
  });

  final VideoGame game;
  final List<_Badge> badges;
  final DateTime now;
  final CacheTtlEntry? ttlEntry;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 275,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(game.emoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      game.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: 'Edit on Server (makes local caches stale)',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      onPressed: onEdit,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${game.id} · ${game.genre.label} · ${game.platform.label} · '
                '${game.releaseYear}',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                '${game.studio} · Score ${game.rating}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if (ttlEntry != null) ...[
                const SizedBox(height: 8),
                TtlIndicator(entry: ttlEntry, now: now),
              ],
              if (badges.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: badges
                      .map(
                        (b) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: b.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            b.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: b.color,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
