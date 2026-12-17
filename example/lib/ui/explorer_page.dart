import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:example/data/game_repository.dart';
import 'package:example/data/log_store.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/widgets/game_form.dart';
import 'package:example/ui/widgets/log_panel.dart';
import 'package:example/ui/widgets/source_viewer.dart';
import 'package:example/ui/widgets/ttl_indicator.dart';
import 'package:flutter/material.dart';

enum _TtlUnit {
  seconds('sec'),
  minutes('min'),
  none('No TTL');

  const _TtlUnit(this.label);
  final String label;
}

class ExplorerPage extends StatefulWidget {
  const ExplorerPage({
    super.key,
    required this.repository,
    required this.logStore,
  });

  final GameRepository repository;
  final OperationLogStore logStore;

  @override
  State<ExplorerPage> createState() => _ExplorerPageState();
}

class _ExplorerPageState extends State<ExplorerPage> {
  int _selectedTab = 0;

  // Client request controls
  RequestType _requestType = RequestType.global;
  final _titleSearchController = TextEditingController();
  GameGenre? _genreFilter;
  GamePlatform? _platformFilter;

  // Editable TTL (defaults to 5 minutes)
  final _ttlValueController = TextEditingController(text: '5');
  _TtlUnit _ttlUnit = _TtlUnit.minutes;

  bool _allowExpired = false;
  bool _usePagination = false;
  int _page = 1;
  static const int _pageSize = 6;

  // Live clock for TTL countdown bars
  Timer? _clockTimer;
  DateTime _now = DateTime.now();

  // Client results
  List<VideoGame> _clientGames = const [];
  bool _loadingClient = false;
  String? _statusBanner;

  // Independent source snapshots
  List<VideoGame> _memoryItems = const [];
  List<VideoGame> _hiveItems = const [];
  List<VideoGame> _serverItems = const [];

  Duration? get _currentTtl {
    if (_ttlUnit == _TtlUnit.none) return null;
    final parsed = int.tryParse(_ttlValueController.text.trim());
    if (parsed == null || parsed <= 0) return null;
    return _ttlUnit == _TtlUnit.minutes
        ? Duration(minutes: parsed)
        : Duration(seconds: parsed);
  }

  void _applyTtlPreset(int value, _TtlUnit unit) {
    setState(() {
      _ttlUnit = unit;
      if (unit != _TtlUnit.none) {
        _ttlValueController.text = value.toString();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    widget.repository.addListener(_refreshSourceSnapshots);
    widget.repository.connectivityService.addListener(_onConnectivityChanged);
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await widget.repository.initializeAndSeed();
    await _refreshSourceSnapshots();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _titleSearchController.dispose();
    _ttlValueController.dispose();
    widget.repository.removeListener(_refreshSourceSnapshots);
    widget.repository.connectivityService.removeListener(
      _onConnectivityChanged,
    );
    super.dispose();
  }

  void _onConnectivityChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshSourceSnapshots() async {
    final results = await Future.wait([
      widget.repository.inspectMemoryCache(),
      widget.repository.inspectHiveCache(),
      widget.repository.inspectServerDatabase(),
    ]);
    if (!mounted) return;
    setState(() {
      _memoryItems = results[0];
      _hiveItems = results[1];
      _serverItems = results[2];
    });
  }

  RequestDetails _buildListDetails() {
    final titleText = _titleSearchController.text.trim();
    final filter =
        (titleText.isNotEmpty || _genreFilter != null || _platformFilter != null)
        ? GameFilter(
            titleQuery: titleText.isEmpty ? null : titleText,
            genre: _genreFilter,
            platform: _platformFilter,
          )
        : null;
    final supportsPagination = _requestType != RequestType.allLocal;
    return RequestDetails(
      requestType: _requestType,
      filter: filter,
      pagination: (supportsPagination && _usePagination)
          ? Pagination.page(_page, pageSize: _pageSize)
          : null,
      ttl: _currentTtl,
      allowExpired: _allowExpired,
    );
  }

  Future<void> _loadClientGames() async {
    setState(() {
      _loadingClient = true;
      _statusBanner = null;
    });
    try {
      final items = await widget.repository.fetchGames(
        details: _buildListDetails(),
      );
      if (!mounted) return;
      setState(() {
        _clientGames = items;
        _statusBanner =
            'Loaded ${items.length} game${items.length == 1 ? '' : 's'} '
            'via RequestType.${_requestType.name} '
            '(TTL: ${_currentTtl != null ? TtlIndicator.formatDuration(_currentTtl!) : 'none'})';
      });
    } finally {
      if (mounted) setState(() => _loadingClient = false);
      await _refreshSourceSnapshots();
    }
  }

  Future<void> _fetchStaffPicks() async {
    setState(() {
      _loadingClient = true;
      _statusBanner = null;
    });
    const staffPickIds = {'game-01', 'game-04', 'game-07', 'game-08'};
    try {
      final effectiveType = _requestType == RequestType.allLocal
          ? RequestType.local
          : _requestType;
      final (items, missing) = await widget.repository.fetchGamesByIds(
        staffPickIds,
        details: RequestDetails(
          requestType: effectiveType,
          ttl: _currentTtl,
          allowExpired: _allowExpired,
        ),
      );
      if (!mounted) return;
      setState(() {
        _clientGames = items;
        _statusBanner = missing.isEmpty
            ? 'Staff Picks (getByIds): loaded all ${items.length} games!'
            : 'Staff Picks (getByIds): ${items.length} found, '
                  '${missing.length} missing (${missing.join(", ")})';
      });
    } finally {
      if (mounted) setState(() => _loadingClient = false);
      await _refreshSourceSnapshots();
    }
  }

  Future<void> _inspectById(VideoGame game) async {
    if (game.id == null) return;
    final effectiveType = _requestType == RequestType.allLocal
        ? RequestType.local
        : _requestType;
    final fetched = await widget.repository.fetchGameById(
      game.id!,
      details: RequestDetails(
        requestType: effectiveType,
        ttl: _currentTtl,
        allowExpired: _allowExpired,
      ),
    );
    if (!mounted) return;
    if (fetched != null) {
      setState(() {
        _clientGames = _clientGames
            .map((g) => g.id == fetched.id ? fetched : g)
            .toList();
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fetched != null
              ? 'getById("${game.id}") → ${fetched.title} (Score ${fetched.rating})'
              : 'getById("${game.id}") → null (not cached or offline)',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    await _refreshSourceSnapshots();
  }

  Future<void> _boostRating(VideoGame game) async {
    final updated = game.copyWith(rating: (game.rating + 1).clamp(1, 100));
    final saved = await widget.repository.saveGame(
      updated,
      details: RequestDetails.write(ttl: _currentTtl),
    );
    if (!mounted) return;
    if (saved != null) {
      setState(() {
        _clientGames = _clientGames
            .map((g) => g.id == saved.id ? saved : g)
            .toList();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Write for "${game.title}" failed — queued for retry! '
            'Check the Operation Log.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
    await _refreshSourceSnapshots();
  }

  Future<void> _deleteGame(VideoGame game) async {
    if (game.id == null) return;
    final ok = await widget.repository.removeGame(game.id!);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _clientGames = _clientGames.where((g) => g.id != game.id).toList();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Delete for "${game.title}" failed — queued for retry! '
            'Toggle back online to replay.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
    await _refreshSourceSnapshots();
  }

  Future<void> _saveNewClientGame(VideoGame game) async {
    final saved = await widget.repository.saveGame(
      game,
      details: RequestDetails.write(ttl: _currentTtl),
    );
    if (!mounted) return;
    if (saved != null) {
      setState(() {
        _clientGames = [saved, ..._clientGames];
        _statusBanner =
            'Saved "${saved.title}" (${saved.id}) via Repository.setItem '
            'across L3 Server, L2 Hive, and L1 Memory!';
      });
    } else {
      setState(() {
        _statusBanner =
            'Write for "${game.title}" failed — queued in '
            'HiveOperationsPersistence for retry!';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Write for "${game.title}" failed — queued for retry! '
            'Check the Operation Log.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
    await _refreshSourceSnapshots();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 960;
    final isOnline = widget.repository.connectivityService.isOnline;
    final sim500 = widget.repository.serverSource.simulateServerError;
    final pendingCount = widget.repository.retryPolicy.pendingOperations.length;

    final memoryItemsById = {
      for (final g in _memoryItems)
        if (g.id != null) g.id!: g,
    };
    final hiveItemsById = {
      for (final g in _hiveItems)
        if (g.id != null) g.id!: g,
    };

    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.sports_esports_outlined),
        selectedIcon: Icon(Icons.sports_esports),
        label: 'Client App',
      ),
      NavigationDestination(
        icon: Badge.count(
          count: _memoryItems.length,
          child: const Icon(Icons.memory_outlined),
        ),
        label: 'L1 Memory',
      ),
      NavigationDestination(
        icon: Badge.count(
          count: _hiveItems.length,
          child: const Icon(Icons.storage_outlined),
        ),
        label: 'L2 Hive',
      ),
      NavigationDestination(
        icon: Badge.count(
          count: _serverItems.length,
          child: const Icon(Icons.cloud_outlined),
        ),
        label: 'L3 Server',
      ),
      if (!isWide)
        NavigationDestination(
          icon: Badge.count(
            count: widget.logStore.entries.length,
            child: const Icon(Icons.terminal),
          ),
          label: 'Logs',
        ),
    ];

    final effectiveTab = _selectedTab.clamp(0, destinations.length - 1);

    Widget activeBody;
    switch (effectiveTab) {
      case 0:
        activeBody = _buildClientExplorer(
          theme,
          memoryItemsById,
          hiveItemsById,
        );
      case 1:
        activeBody = SourceViewer(
          title: 'L1: LocalMemorySource',
          subtitle: 'Fast in-memory RAM cache (cleared on app restart)',
          icon: Icons.memory,
          accentColor: Colors.teal,
          items: _memoryItems,
          memoryItemsById: memoryItemsById,
          hiveItemsById: hiveItemsById,
          serverItems: _serverItems,
          isServer: false,
          now: _now,
          ttlEntries: widget.repository.memoryTtlEntries,
          onSearchByTitle: widget.repository.memorySource.searchByTitle,
          onClear: widget.repository.clearMemoryCache,
        );
      case 2:
        activeBody = SourceViewer(
          title: 'L2: HiveSource',
          subtitle: 'Durable local storage (IndexedDB on web / disk on native)',
          icon: Icons.storage,
          accentColor: Colors.indigo,
          items: _hiveItems,
          memoryItemsById: memoryItemsById,
          hiveItemsById: hiveItemsById,
          serverItems: _serverItems,
          isServer: false,
          now: _now,
          ttlEntries: widget.repository.hiveTtlEntries,
          onSearchByTitle: widget.repository.hiveSource.searchByTitle,
          onClear: widget.repository.clearHiveCache,
        );
      case 3:
        activeBody = SourceViewer(
          title: 'L3: Simulated Server (Hive-backed Remote)',
          subtitle:
              'A Hive-backed LocalSource masquerading as SourceType.remote, '
              'persisting across reloads with 24 seeded fixtures',
          icon: Icons.cloud,
          accentColor: Colors.deepPurple,
          items: _serverItems,
          memoryItemsById: memoryItemsById,
          hiveItemsById: hiveItemsById,
          serverItems: _serverItems,
          isServer: true,
          now: _now,
          onSearchByTitle: widget.repository.serverSource.searchByTitle,
          onAddServerRecord: (game) async {
            await widget.repository.serverSource.addServerOnlyRecord(game);
            await _refreshSourceSnapshots();
          },
          onUpdateServerRecord: (game) async {
            await widget.repository.serverSource.updateServerOnlyRecord(game);
            await _refreshSourceSnapshots();
          },
        );
      default:
        activeBody = OperationLogPanel(logStore: widget.logStore);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Text('🕹️'),
            SizedBox(width: 8),
            Text(
              'Arcade Vault · dash_data_layer',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        actions: [
          if (pendingCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(3),
                ),
                avatar: const Icon(
                  Icons.schedule_send,
                  size: 16,
                  color: Colors.purple,
                ),
                label: Text(
                  '$pendingCount Queued Retr${pendingCount == 1 ? 'y' : 'ies'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                backgroundColor: Colors.purple.withValues(alpha: 0.12),
                side: BorderSide(color: Colors.purple.withValues(alpha: 0.3)),
              ),
            ),
          // Fake 500 Server Error toggle
          Tooltip(
            message:
                'Simulate 500 Internal Server Error to test exponential backoff retries',
            child: FilterChip(
              avatar: Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: sim500 ? Colors.red : null,
              ),
              label: Text(sim500 ? '500 Errors: ON' : '500 Errors: OFF'),
              selected: sim500,
              selectedColor: Colors.red.withValues(alpha: 0.16),
              onSelected: widget.repository.setSimulateServerError,
            ),
          ),
          const SizedBox(width: 8),
          // Fake Connectivity Online/Offline toggle
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: (isOnline ? Colors.green : Colors.red).withValues(
                alpha: 0.12,
              ),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: (isOnline ? Colors.green : Colors.red).withValues(
                  alpha: 0.4,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isOnline ? Icons.wifi : Icons.wifi_off,
                  size: 16,
                  color: isOnline ? Colors.green.shade700 : Colors.red.shade700,
                ),
                const SizedBox(width: 6),
                Text(
                  isOnline ? 'Online' : 'Offline',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: isOnline
                        ? Colors.green.shade800
                        : Colors.red.shade800,
                  ),
                ),
                Switch(
                  value: isOnline,
                  activeThumbColor: Colors.green,
                  inactiveThumbColor: Colors.red,
                  onChanged: widget.repository.connectivityService.setOnline,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Clear all local caches (L1 Memory + L2 Hive)',
            icon: const Icon(Icons.cleaning_services_outlined),
            onPressed: widget.repository.clearAllLocalCaches,
          ),
          const SizedBox(width: 4),
          Tooltip(
            message:
                'Nuke L1 Memory, L2 Hive, L3 Server DB, and queued retries, '
                'then re-seed all fixtures',
            child: OutlinedButton.icon(
              onPressed: () async {
                await widget.repository.resetAllData();
                if (!mounted) return;
                setState(() {
                  _clientGames = const [];
                  _statusBanner =
                      'Reset complete — cleared all caches & re-seeded '
                      '${seedVideoGames.length} server fixtures.';
                });
                await _refreshSourceSnapshots();
              },
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('Reset'),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              children: [
                NavigationBar(
                  selectedIndex: effectiveTab,
                  onDestinationSelected: (idx) {
                    setState(() => _selectedTab = idx);
                    _refreshSourceSnapshots();
                  },
                  destinations: destinations,
                  height: 64,
                ),
                const Divider(height: 1),
                Expanded(child: activeBody),
              ],
            ),
          ),
          if (isWide)
            SizedBox(
              width: 390,
              child: OperationLogPanel(logStore: widget.logStore),
            ),
        ],
      ),
    );
  }

  Widget _buildClientExplorer(
    ThemeData theme,
    Map<String, VideoGame> memoryItemsById,
    Map<String, VideoGame> hiveItemsById,
  ) {
    final supportsPagination = _requestType != RequestType.allLocal;
    final memTtls = widget.repository.memoryTtlEntries;
    final hiveTtls = widget.repository.hiveTtlEntries;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Request controls card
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
                Text(
                  'Search & RequestDetails Controls',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Title Search
                    SizedBox(
                      width: 220,
                      child: TextField(
                        controller: _titleSearchController,
                        decoration: InputDecoration(
                          labelText: 'Search by Title',
                          hintText: 'e.g. zelda, mario...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: _titleSearchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 16),
                                  onPressed: () {
                                    setState(() {
                                      _titleSearchController.clear();
                                      _page = 1;
                                    });
                                  },
                                )
                              : null,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() => _page = 1),
                        onSubmitted: (_) => _loadClientGames(),
                      ),
                    ),
                    // RequestType
                    SizedBox(
                      width: 155,
                      child: DropdownButtonFormField<RequestType>(
                        isExpanded: true,
                        initialValue: _requestType,
                        decoration: const InputDecoration(
                          labelText: 'RequestType',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: RequestType.values
                            .map(
                              (rt) => DropdownMenuItem(
                                value: rt,
                                child: Text(rt.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _requestType = v);
                        },
                      ),
                    ),
                    // Genre Filter
                    SizedBox(
                      width: 165,
                      child: DropdownButtonFormField<GameGenre?>(
                        isExpanded: true,
                        initialValue: _genreFilter,
                        decoration: const InputDecoration(
                          labelText: 'Filter: Genre',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<GameGenre?>(
                            value: null,
                            child: Text('Any Genre'),
                          ),
                          ...GameGenre.values.map(
                            (g) => DropdownMenuItem<GameGenre?>(
                              value: g,
                              child: Text('${g.emoji} ${g.label}'),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          _genreFilter = v;
                          _page = 1;
                        }),
                      ),
                    ),
                    // Platform Filter
                    SizedBox(
                      width: 165,
                      child: DropdownButtonFormField<GamePlatform?>(
                        isExpanded: true,
                        initialValue: _platformFilter,
                        decoration: const InputDecoration(
                          labelText: 'Filter: Platform',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<GamePlatform?>(
                            value: null,
                            child: Text('Any Platform'),
                          ),
                          ...GamePlatform.values.map(
                            (p) => DropdownMenuItem<GamePlatform?>(
                              value: p,
                              child: Text(p.label),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          _platformFilter = v;
                          _page = 1;
                        }),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Editable Remote Cache TTL row (default 5 minutes)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 82,
                          child: TextField(
                            controller: _ttlValueController,
                            enabled: _ttlUnit != _TtlUnit.none,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'TTL',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 105,
                          child: DropdownButtonFormField<_TtlUnit>(
                            isExpanded: true,
                            initialValue: _ttlUnit,
                            decoration: const InputDecoration(
                              labelText: 'Unit',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: _TtlUnit.values
                                .map(
                                  (u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _ttlUnit = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    ActionChip(
                      label: const Text('5s'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyTtlPreset(5, _TtlUnit.seconds),
                    ),
                    ActionChip(
                      label: const Text('30s'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyTtlPreset(30, _TtlUnit.seconds),
                    ),
                    ActionChip(
                      label: const Text('5m (default)'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _applyTtlPreset(5, _TtlUnit.minutes),
                    ),
                    FilterChip(
                      label: const Text('allowExpired'),
                      selected: _allowExpired,
                      onSelected: (v) => setState(() => _allowExpired = v),
                    ),
                    if (supportsPagination) ...[
                      FilterChip(
                        label: const Text('Paginate (6/page)'),
                        selected: _usePagination,
                        onSelected: (v) => setState(() {
                          _usePagination = v;
                          _page = 1;
                        }),
                      ),
                      if (_usePagination)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton.outlined(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chevron_left, size: 18),
                              onPressed: _page > 1
                                  ? () {
                                      setState(() => _page--);
                                      _loadClientGames();
                                    }
                                  : null,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Text(
                                'Page $_page',
                                style: theme.textTheme.labelLarge,
                              ),
                            ),
                            IconButton.outlined(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chevron_right, size: 18),
                              onPressed: () {
                                setState(() => _page++);
                                _loadClientGames();
                              },
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _loadingClient ? null : _loadClientGames,
                      icon: _loadingClient
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Load Games (getItems)'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _loadingClient ? null : _fetchStaffPicks,
                      icon: const Icon(Icons.star_outline, size: 18),
                      label: const Text('Staff Picks (getByIds)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Inline Save New Game form (runs full Repository.setItem across all sources)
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
                      Icons.save_alt_outlined,
                      color: theme.colorScheme.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Save a New Game via Client (Repository.setItem)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Runs a full Repository.setItem through SourceList, hitting '
                  'all sources (L3 Server, L2 Hive, and L1 Memory). When '
                  'Offline or 500 Errors are enabled, the write queues for '
                  'automatic retry.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                GameForm(
                  submitLabel: 'Save via Client',
                  onSubmit: _saveNewClientGame,
                ),
              ],
            ),
          ),
        ),

        if (_statusBanner != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _statusBanner!,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],

        const SizedBox(height: 16),

        if (_clientGames.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.35,
            ),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Text('🎮', style: TextStyle(fontSize: 36)),
                  const SizedBox(height: 8),
                  Text(
                    'Ready to explore dash_data_layer!',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Try this walkthrough:\n'
                    '1. Click "Load Games" (default 5m TTL, or click 5s to watch TTL expire live!).\n'
                    '2. Visit L3 Server, edit an existing cached game (making L1/L2 stale), then use RequestType.refresh here to pull fresh data.\n'
                    '3. Search by title (e.g. "zelda" or "mario") across remote or local sources.\n'
                    '4. Toggle Connectivity OFFLINE, boost a score or add a game, then toggle ONLINE to watch queued writes replay!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _clientGames.map((game) {
              final inMem = memoryItemsById.containsKey(game.id);
              final inHive = hiveItemsById.containsKey(game.id);
              final ttlEntry = memTtls[game.id] ?? hiveTtls[game.id];
              return SizedBox(
                width: 280,
                child: Card(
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
                            Text(
                              game.emoji,
                              style: const TextStyle(fontSize: 24),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                game.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                '${game.rating}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${game.studio} · ${game.releaseYear}',
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          '${game.genre.label} · ${game.platform.label} · ${game.id}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: [
                            if (inMem)
                              const _CacheDot(
                                label: 'L1 Mem',
                                color: Colors.teal,
                              ),
                            if (inHive)
                              const _CacheDot(
                                label: 'L2 Hive',
                                color: Colors.indigo,
                              ),
                          ],
                        ),
                        if (ttlEntry != null) ...[
                          const SizedBox(height: 8),
                          TtlIndicator(entry: ttlEntry, now: _now),
                        ],
                        const Divider(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Tooltip(
                              message:
                                  'Calls Repository.getById(id) using the '
                                  'selected RequestType, TTL, and allowExpired '
                                  'settings',
                              child: TextButton(
                                onPressed: () => _inspectById(game),
                                child: const Text('getById'),
                              ),
                            ),
                            Tooltip(
                              message:
                                  'Increments Metascore by +1 (max 100) and '
                                  'saves via Repository.setItem (queues for '
                                  'retry when Offline or 500 Errors are ON)',
                              child: TextButton.icon(
                                onPressed: () => _boostRating(game),
                                icon: const Icon(
                                  Icons.thumb_up_alt_outlined,
                                  size: 15,
                                ),
                                label: const Text('+1'),
                              ),
                            ),
                            IconButton(
                              tooltip:
                                  'Deletes via Repository.deleteItem(id) '
                                  '(queues for retry when Offline or 500 '
                                  'Errors are ON)',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              onPressed: () => _deleteGame(game),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _CacheDot extends StatelessWidget {
  const _CacheDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}
