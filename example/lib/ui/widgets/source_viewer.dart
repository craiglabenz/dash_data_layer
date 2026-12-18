import 'package:example/data/searchable_sources.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/widgets/game_form.dart';
import 'package:example/ui/widgets/ttl_indicator.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Independent, browsable content viewer for a single [Source] layer
/// (L1 Memory, L2 Hive, or L3 Simulated Server), built with `pkg:una`.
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
    await showUnaDialog<void>(
      context: context,
      builder: (context) => UnaDialog(
        title: Text('Edit "${game.title}" on Simulated Server'),
        description: const Text(
          'Modifying this record directly on the server simulates another '
          'client changing remote state. Local L1/L2 caches will hold the '
          'stale version until refreshed or TTL expires.',
        ),
        actions: [
          UnaButton.outline(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
        style: const UnaDialogTheme(
          crossAxisAlignment: CrossAxisAlignment.stretch,
        ),
        child: SizedBox(
          width: 560,
          child: GameForm(
            initialGame: game,
            submitLabel: 'Update on Server DB',
            onSubmit: (updated) async {
              await widget.onUpdateServerRecord!(updated);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;
    final displayedItems = _filteredItems ?? widget.items;
    final presentIds = widget.items.map((g) => g.id).whereType<String>().toSet();
    final missingFromThisSource = widget.isServer
        ? const <VideoGame>[]
        : widget.serverItems.where((g) => !presentIds.contains(g.id)).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header banner
        UnaCard(
          style: UnaCardTheme(
            padding: const EdgeInsets.all(14),
            backgroundColor: widget.accentColor.withValues(alpha: 0.08),
            border: UnaBorder.all(
              color: widget.accentColor.withValues(alpha: 0.35),
            ),
          ),
          child: UnaRow(
            gap: GapSize.md,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: widget.accentColor.withValues(alpha: 0.18),
                  borderRadius: theme.radii.sm,
                ),
                child: Center(
                  child: PhosphorIcon(
                    widget.icon,
                    color: widget.accentColor,
                    size: 20,
                  ),
                ),
              ),
              Expanded(
                child: UnaColumn(
                  gap: GapSize.xs,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: theme.textTheme.large.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(widget.subtitle, style: theme.textTheme.muted),
                  ],
                ),
              ),
              UnaBadge.outline(
                backgroundColor: widget.accentColor.withValues(alpha: 0.14),
                foregroundColor: widget.accentColor,
                child: Text('${widget.items.length} stored'),
              ),
              if (!widget.isServer)
                UnaBadge.outline(
                  backgroundColor: scheme.warning.withValues(alpha: 0.14),
                  foregroundColor: scheme.warning,
                  child: Text('${missingFromThisSource.length} not cached'),
                ),
              if (widget.onClear != null)
                UnaButton.outline(
                  size: UnaButtonSize.sm,
                  leading: const PhosphorIcon(PhosphorIconsRegular.broom),
                  onPressed: widget.items.isEmpty ? null : widget.onClear,
                  child: const Text('Clear Cache'),
                ),
            ],
          ),
        ),

        // Server-only form to simulate another client saving new records
        if (widget.isServer && widget.onAddServerRecord != null) ...[
          const Gap.md(),
          UnaCard(
            title: UnaRow(
              gap: GapSize.sm,
              children: [
                PhosphorIcon(
                  PhosphorIconsRegular.cloudArrowUp,
                  color: widget.accentColor,
                  size: 18,
                ),
                const Text('Simulate Another Client Adding a Server Record'),
              ],
            ),
            description: const Text(
              'Writes directly to the simulated remote database without '
              'touching L1 Memory or L2 Hive. You can also click the edit '
              'button on any existing card below to make local caches stale.',
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: GameForm(
                submitLabel: 'Add to Server DB',
                onSubmit: widget.onAddServerRecord!,
              ),
            ),
          ),
        ],

        const Gap.md(),

        // Source-level title search bar (uses source.searchByTitle)
        UnaRow(
          gap: GapSize.md,
          children: [
            Expanded(
              child: Text(
                widget.isServer
                    ? 'All Records on Simulated Server '
                          '(${displayedItems.length}/${widget.items.length})'
                    : 'Currently Cached in ${widget.title} '
                          '(${displayedItems.length}/${widget.items.length})',
                style: theme.textTheme.small.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(
              width: 260,
              child: UnaTextField(
                controller: _searchController,
                placeholder: const Text('Search this source by title...'),
                clearable: true,
                leading: PhosphorIcon(
                  PhosphorIconsRegular.magnifyingGlass,
                  size: 16,
                  color: scheme.mutedForeground,
                ),
                onChanged: _runSearch,
              ),
            ),
          ],
        ),
        const Gap.sm(),
        if (displayedItems.isEmpty)
          UnaCard(
            child: UnaEmpty(
              title: Text(
                _searchController.text.trim().isNotEmpty
                    ? 'No matching records'
                    : 'No records cached yet',
              ),
              description: Text(
                _searchController.text.trim().isNotEmpty
                    ? 'No records in this source match '
                          '"${_searchController.text.trim()}".'
                    : 'Load data in the Client App tab to see write-through '
                          'caching in action.',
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
                    _BadgeSpec('Server Only', scheme.warning),
                  if (staleLocally)
                    _BadgeSpec('Stale Locally', scheme.destructive),
                  if (widget.isServer && inMem)
                    _BadgeSpec('In L1 Memory', scheme.success),
                  if (widget.isServer && inHive)
                    _BadgeSpec('In L2 Hive', scheme.tint),
                ],
              );
            }).toList(),
          ),

        // Missing from local cache section (for local sources only)
        if (!widget.isServer && missingFromThisSource.isNotEmpty) ...[
          const Gap.xl(),
          Text(
            'On Server, Missing from ${widget.title} '
            '(${missingFromThisSource.length})',
            style: theme.textTheme.small.copyWith(
              fontWeight: FontWeight.w600,
              color: scheme.warning,
            ),
          ),
          const Gap.sm(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: missingFromThisSource.map((game) {
              return UnaChip(
                variant: UnaChipVariant.soft,
                leading: Text(game.emoji),
                label: Text('${game.title} (${game.id})'),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _BadgeSpec {
  const _BadgeSpec(this.label, this.color);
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
  final List<_BadgeSpec> badges;
  final DateTime now;
  final CacheTtlEntry? ttlEntry;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;
    return UnaCard(
      style: const UnaCardTheme(
        width: 280,
        padding: EdgeInsets.all(12),
      ),
      child: UnaColumn(
        gap: GapSize.xs,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UnaRow(
            gap: GapSize.sm,
            children: [
              Text(game.emoji, style: const TextStyle(fontSize: 18)),
              Expanded(
                child: Text(
                  game.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.small.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (onEdit != null)
                UnaIconButton.ghost(
                  size: UnaButtonSize.sm,
                  tooltip: 'Edit on Server (makes local caches stale)',
                  semanticLabel: 'Edit ${game.title} on server',
                  icon: const PhosphorIcon(PhosphorIconsRegular.pencilSimple),
                  onPressed: onEdit,
                ),
            ],
          ),
          Text(
            '${game.id} · ${game.genre.label} · ${game.platform.label} · '
            '${game.releaseYear}',
            style: theme.textTheme.caption,
          ),
          Text(
            '${game.studio} · Score ${game.rating}',
            style: theme.textTheme.caption.copyWith(
              color: scheme.mutedForeground,
            ),
          ),
          if (ttlEntry != null) ...[
            const Gap.xs(),
            TtlIndicator(entry: ttlEntry, now: now),
          ],
          if (badges.isNotEmpty) ...[
            const Gap.xs(),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: badges
                  .map(
                    (b) => UnaBadge.outline(
                      backgroundColor: b.color.withValues(alpha: 0.14),
                      foregroundColor: b.color,
                      child: Text(b.label),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
