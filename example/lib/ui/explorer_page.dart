import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:example/data/game_repository.dart';
import 'package:example/data/log_store.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/widgets/game_form.dart';
import 'package:example/ui/widgets/inspector_sidebar.dart';
import 'package:example/ui/widgets/source_viewer.dart';
import 'package:example/ui/widgets/ttl_indicator.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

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
  List<VideoGame> _hiveItems = const [];
  List<VideoGame> _serverItems = const [];

  // Resizable right sidebar width on wide screens
  static const double _defaultSidebarWidth = 400;
  static const double _minSidebarWidth = 280;
  static const double _minMainPaneWidth = 480;
  double _sidebarWidth = _defaultSidebarWidth;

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

  void _showToast(
    String title, {
    String? description,
    UnaToastVariant variant = UnaToastVariant.neutral,
  }) {
    UnaToaster.maybeOf(context)?.show(
      UnaToast(
        variant: variant,
        title: Text(title),
        description: description == null ? null : Text(description),
      ),
    );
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
      widget.repository.inspectHiveCache(),
      widget.repository.inspectServerDatabase(),
    ]);
    if (!mounted) return;
    setState(() {
      _hiveItems = results[0];
      _serverItems = results[1];
    });
  }

  RequestDetails _buildListDetails() {
    final titleText = _titleSearchController.text.trim();
    final filter =
        (titleText.isNotEmpty ||
            _genreFilter != null ||
            _platformFilter != null)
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
      final (items, isStale) = await widget.repository.fetchGames(
        details: _buildListDetails(),
      );
      if (!mounted) return;
      setState(() {
        _clientGames = items;
        _statusBanner =
            'Loaded ${items.length} game${items.length == 1 ? '' : 's'} '
            'via RequestType.${_requestType.name} '
            '(TTL: ${_currentTtl != null ? TtlIndicator.formatDuration(_currentTtl!) : 'none'})'
            '${isStale ? ' · STALE (served from expired cache)' : ''}';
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
      final (items, missing, isStale) = await widget.repository.fetchGamesByIds(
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
        final staleSuffix = isStale ? ' · STALE (expired cache)' : '';
        _statusBanner = missing.isEmpty
            ? 'Staff Picks (getByIds): loaded all ${items.length} games!'
                  '$staleSuffix'
            : 'Staff Picks (getByIds): ${items.length} found, '
                  '${missing.length} missing (${missing.join(", ")})'
                  '$staleSuffix';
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
    final (fetched, isStale) = await widget.repository.fetchGameById(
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
    _showToast(
      fetched != null
          ? 'getById("${game.id}") → ${fetched.title}'
                '${isStale ? ' (STALE)' : ''}'
          : 'getById("${game.id}") → null',
      description: fetched != null
          ? 'Score ${fetched.rating} · ${fetched.studio}'
          : 'Not cached locally or offline',
      variant: fetched != null
          ? (isStale ? UnaToastVariant.warning : UnaToastVariant.success)
          : UnaToastVariant.warning,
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
      _showToast(
        'Write queued for retry',
        description:
            '"${game.title}" failed and is stored in HiveOperationsPersistence.',
        variant: UnaToastVariant.warning,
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
      _showToast(
        'Delete queued for retry',
        description:
            '"${game.title}" delete failed — toggle back online to replay.',
        variant: UnaToastVariant.warning,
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
            'to Server DB and Local Hive Cache!';
      });
      _showToast(
        'Saved "${saved.title}"',
        description: 'Persisted to Server DB and Local Hive Cache.',
        variant: UnaToastVariant.success,
      );
    } else {
      setState(() {
        _statusBanner =
            'Write for "${game.title}" failed — queued in '
            'HiveOperationsPersistence for retry!';
      });
      _showToast(
        'Write queued for retry',
        description:
            '"${game.title}" failed — toggle Online or turn off 500 Errors to '
            'watch it replay.',
        variant: UnaToastVariant.warning,
      );
    }
    await _refreshSourceSnapshots();
  }

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 960;
    final maxSidebarWidth = (screenWidth - _minMainPaneWidth).clamp(
      _minSidebarWidth,
      900.0,
    );
    final effectiveSidebarWidth = _sidebarWidth.clamp(
      _minSidebarWidth,
      maxSidebarWidth,
    );
    final isOnline = widget.repository.connectivityService.isOnline;
    final sim500 = widget.repository.serverSource.simulateServerError;
    final pendingCount = widget.repository.retryPolicy.pendingOperations.length;

    final localItemsById = {
      for (final g in _hiveItems)
        if (g.id != null) g.id!: g,
    };

    final tabCount = isWide ? 3 : 4;
    final effectiveTab = _selectedTab.clamp(0, tabCount - 1);

    Widget activeBody;
    switch (effectiveTab) {
      case 0:
        activeBody = _buildClientExplorer(theme, localItemsById);
      case 1:
        activeBody = SourceViewer(
          title: 'Local Cache (HiveSource)',
          subtitle: 'Durable local storage (IndexedDB on web / disk on native)',
          icon: PhosphorIconsRegular.database,
          accentColor: scheme.tint,
          items: _hiveItems,
          localItemsById: localItemsById,
          serverItems: _serverItems,
          isServer: false,
          now: _now,
          ttlEntries: widget.repository.hiveTtlEntries,
          onSearchByTitle: widget.repository.hiveSource.searchByTitle,
          onClear: widget.repository.clearHiveCache,
        );
      case 2:
        activeBody = SourceViewer(
          title: 'Simulated Server (Hive-backed Remote)',
          subtitle:
              'A Hive-backed LocalSource masquerading as SourceType.remote, '
              'persisting across reloads with 24 seeded fixtures',
          icon: PhosphorIconsRegular.cloud,
          accentColor: scheme.primary,
          items: _serverItems,
          localItemsById: localItemsById,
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
        activeBody = InspectorSidebar(
          details: _buildListDetails(),
          logStore: widget.logStore,
          showLeftBorder: false,
        );
    }

    return UnaScaffold(
      appBar: UnaAppBar(
        maxWidth: double.infinity,
        centerTitle: false,
        title: UnaRow(
          gap: GapSize.sm,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🕹️'),
            Flexible(
              child: Text(
                'Arcade Vault · Dash Data Layer',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.large.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (pendingCount > 0)
            UnaBadge.outline(
              backgroundColor: scheme.chart2.withValues(alpha: 0.14),
              foregroundColor: scheme.chart2,
              child: Text(
                '$pendingCount Queued Retr${pendingCount == 1 ? 'y' : 'ies'}',
              ),
            ),
          UnaTooltip(
            builder: (_) => const Text(
              'Simulate 500 Internal Server Error to test exponential backoff '
              'retries',
            ),
            child: UnaChip(
              leading: PhosphorIcon(
                PhosphorIconsRegular.warning,
                color: sim500 ? scheme.destructive : null,
              ),
              label: Text(sim500 ? '500 Errors: ON' : '500 Errors: OFF'),
              selected: sim500,
              onSelected: widget.repository.setSimulateServerError,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (isOnline ? scheme.success : scheme.destructive)
                  .withValues(alpha: 0.12),
              borderRadius: theme.radii.sm,
              border: Border.all(
                color: (isOnline ? scheme.success : scheme.destructive)
                    .withValues(alpha: 0.4),
              ),
            ),
            child: UnaRow(
              gap: GapSize.sm,
              mainAxisSize: MainAxisSize.min,
              children: [
                PhosphorIcon(
                  isOnline
                      ? PhosphorIconsRegular.wifiHigh
                      : PhosphorIconsRegular.wifiSlash,
                  size: 16,
                  color: isOnline ? scheme.success : scheme.destructive,
                ),
                UnaSwitch(
                  value: isOnline,
                  controlAffinity: ControlAffinity.trailing,
                  label: Text(
                    isOnline ? 'Online' : 'Offline',
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isOnline ? scheme.success : scheme.destructive,
                    ),
                  ),
                  onChanged: widget.repository.connectivityService.setOnline,
                ),
              ],
            ),
          ),
          UnaIconButton(
            tooltip: 'Clear Local Hive cache',
            semanticLabel: 'Clear Local Hive cache',
            icon: const PhosphorIcon(PhosphorIconsRegular.broom),
            onPressed: widget.repository.clearHiveCache,
          ),
          UnaTooltip(
            builder: (_) => const Text(
              'Nuke Local Hive cache, Server DB, and queued retries, '
              'then re-seed all fixtures',
            ),
            child: UnaButton.outline(
              size: UnaButtonSize.sm,
              leading: const PhosphorIcon(PhosphorIconsRegular.arrowsClockwise),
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
              child: const Text('Reset'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: UnaTabBar<int>(
                      value: effectiveTab,
                      expandTabs: false,
                      onChanged: (idx) {
                        setState(() => _selectedTab = idx);
                        _refreshSourceSnapshots();
                      },
                      tabs: [
                        UnaTab(
                          value: 0,
                          child: UnaRow(
                            gap: GapSize.xs,
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              PhosphorIcon(
                                PhosphorIconsRegular.gameController,
                                size: 16,
                              ),
                              Text('Client App'),
                            ],
                          ),
                        ),
                        UnaTab(
                          value: 1,
                          child: UnaRow(
                            gap: GapSize.xs,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const PhosphorIcon(
                                PhosphorIconsRegular.database,
                                size: 16,
                              ),
                              const Text('Local Cache'),
                              UnaBadge.secondary(
                                child: Text('${_hiveItems.length}'),
                              ),
                            ],
                          ),
                        ),
                        UnaTab(
                          value: 2,
                          child: UnaRow(
                            gap: GapSize.xs,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const PhosphorIcon(
                                PhosphorIconsRegular.cloud,
                                size: 16,
                              ),
                              const Text('Server DB'),
                              UnaBadge.secondary(
                                child: Text('${_serverItems.length}'),
                              ),
                            ],
                          ),
                        ),
                        if (!isWide)
                          UnaTab(
                            value: 3,
                            child: UnaRow(
                              gap: GapSize.xs,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const PhosphorIcon(
                                  PhosphorIconsRegular.code,
                                  size: 16,
                                ),
                                const Text('Code & Logs'),
                                UnaBadge.secondary(
                                  child: Text(
                                    '${widget.logStore.entries.length}',
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const UnaDivider(margin: EdgeInsets.zero),
                  Expanded(child: activeBody),
                ],
              ),
            ),
            if (isWide) ...[
              _HorizontalResizeHandle(
                onDragDelta: (dx) {
                  setState(() {
                    _sidebarWidth = (_sidebarWidth - dx).clamp(
                      _minSidebarWidth,
                      maxSidebarWidth,
                    );
                  });
                },
                onDoubleTap: () {
                  setState(() => _sidebarWidth = _defaultSidebarWidth);
                },
              ),
              SizedBox(
                width: effectiveSidebarWidth,
                child: InspectorSidebar(
                  details: _buildListDetails(),
                  logStore: widget.logStore,
                  showLeftBorder: false,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClientExplorer(
    UnaThemeData theme,
    Map<String, VideoGame> localItemsById,
  ) {
    final scheme = theme.colorScheme;
    final supportsPagination = _requestType != RequestType.allLocal;
    final hiveTtls = widget.repository.hiveTtlEntries;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Request controls card
        UnaCard(
          title: const Text('Search & RequestDetails Controls'),
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: UnaColumn(
              gap: GapSize.md,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 230,
                      child: InputDecorator(
                        label: const Text('Search by Title'),
                        child: UnaTextField(
                          controller: _titleSearchController,
                          placeholder: const Text('e.g. zelda, mario...'),
                          clearable: true,
                          leading: PhosphorIcon(
                            PhosphorIconsRegular.magnifyingGlass,
                            size: 16,
                            color: scheme.mutedForeground,
                          ),
                          onChanged: (_) => setState(() => _page = 1),
                          onSubmitted: (_) => _loadClientGames(),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 165,
                      child: InputDecorator(
                        label: const Text('RequestType'),
                        child: UnaSelect<RequestType>(
                          value: _requestType,
                          onChanged: (v) {
                            if (v != null) setState(() => _requestType = v);
                          },
                          options: [
                            for (final rt in RequestType.values)
                              UnaSelectOption(value: rt, label: rt.name),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 175,
                      child: InputDecorator(
                        label: const Text('Filter: Genre'),
                        child: UnaSelect<String>(
                          value: _genreFilter?.name ?? '_any',
                          onChanged: (v) => setState(() {
                            _genreFilter = (v == null || v == '_any')
                                ? null
                                : GameGenre.values.byName(v);
                            _page = 1;
                          }),
                          options: [
                            const UnaSelectOption(
                              value: '_any',
                              label: 'Any Genre',
                            ),
                            for (final g in GameGenre.values)
                              UnaSelectOption(
                                value: g.name,
                                label: '${g.emoji} ${g.label}',
                              ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 175,
                      child: InputDecorator(
                        label: const Text('Filter: Platform'),
                        child: UnaSelect<String>(
                          value: _platformFilter?.name ?? '_any',
                          onChanged: (v) => setState(() {
                            _platformFilter = (v == null || v == '_any')
                                ? null
                                : GamePlatform.values.byName(v);
                            _page = 1;
                          }),
                          options: [
                            const UnaSelectOption(
                              value: '_any',
                              label: 'Any Platform',
                            ),
                            for (final p in GamePlatform.values)
                              UnaSelectOption(value: p.name, label: p.label),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                // Editable Remote Cache TTL row (default 5 minutes)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    SizedBox(
                      width: 86,
                      child: InputDecorator(
                        label: const Text('TTL'),
                        child: UnaTextField(
                          controller: _ttlValueController,
                          enabled: _ttlUnit != _TtlUnit.none,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 115,
                      child: InputDecorator(
                        label: const Text('Unit'),
                        child: UnaSelect<_TtlUnit>(
                          value: _ttlUnit,
                          onChanged: (v) {
                            if (v != null) setState(() => _ttlUnit = v);
                          },
                          options: [
                            for (final u in _TtlUnit.values)
                              UnaSelectOption(value: u, label: u.label),
                          ],
                        ),
                      ),
                    ),
                    UnaChip(
                      label: const Text('5s'),
                      onPressed: () => _applyTtlPreset(5, _TtlUnit.seconds),
                    ),
                    UnaChip(
                      label: const Text('30s'),
                      onPressed: () => _applyTtlPreset(30, _TtlUnit.seconds),
                    ),
                    UnaChip(
                      label: const Text('5m (default)'),
                      onPressed: () => _applyTtlPreset(5, _TtlUnit.minutes),
                    ),
                    UnaChip(
                      label: const Text('allowExpired'),
                      selected: _allowExpired,
                      onSelected: (v) => setState(() => _allowExpired = v),
                    ),
                    if (supportsPagination) ...[
                      UnaChip(
                        label: const Text('Paginate (6/page)'),
                        selected: _usePagination,
                        onSelected: (v) => setState(() {
                          _usePagination = v;
                          _page = 1;
                        }),
                      ),
                      if (_usePagination)
                        UnaRow(
                          gap: GapSize.xs,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            UnaIconButton.outline(
                              size: UnaButtonSize.sm,
                              semanticLabel: 'Previous page',
                              icon: const PhosphorIcon(
                                PhosphorIconsRegular.caretLeft,
                              ),
                              onPressed: _page > 1
                                  ? () {
                                      setState(() => _page--);
                                      _loadClientGames();
                                    }
                                  : null,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text(
                                'Page $_page',
                                style: theme.textTheme.small.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            UnaIconButton.outline(
                              size: UnaButtonSize.sm,
                              semanticLabel: 'Next page',
                              icon: const PhosphorIcon(
                                PhosphorIconsRegular.caretRight,
                              ),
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
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    UnaButton(
                      loading: _loadingClient,
                      leading: const PhosphorIcon(
                        PhosphorIconsRegular.downloadSimple,
                      ),
                      onPressed: _loadClientGames,
                      child: const Text('Load Games (getItems)'),
                    ),
                    UnaButton.secondary(
                      loading: _loadingClient,
                      leading: const PhosphorIcon(PhosphorIconsRegular.star),
                      onPressed: _fetchStaffPicks,
                      child: const Text('Staff Picks (getByIds)'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        const Gap.md(),

        // Inline Save New Game form (runs full Repository.setItem across all sources)
        UnaCard(
          title: UnaRow(
            gap: GapSize.sm,
            children: [
              PhosphorIcon(
                PhosphorIconsRegular.floppyDisk,
                color: scheme.tint,
                size: 18,
              ),
              const Text('Save a New Game via Client (Repository.setItem)'),
            ],
          ),
          description: const Text(
            'Runs a full Repository.setItem through SourceList, hitting both '
            'Server DB and Local Hive Cache. When Offline or 500 Errors are '
            'enabled, the write queues for automatic retry.',
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: GameForm(
              submitLabel: 'Save via Client',
              onSubmit: _saveNewClientGame,
            ),
          ),
        ),

        if (_statusBanner != null) ...[
          const Gap.sm(),
          UnaAlert(
            title: Text(_statusBanner!),
          ),
        ],

        const Gap.md(),

        if (_clientGames.isEmpty)
          const UnaCard(
            child: UnaEmpty(
              icon: Text('🎮', style: TextStyle(fontSize: 32)),
              title: Text('Ready to explore Dash Data Layer!'),
              description: Text(
                '1. Click "Load Games" (default 5m TTL, or click 5s to watch '
                'TTL expire live!).\n'
                '2. Visit Server DB, edit an existing cached game (making '
                'Local Cache stale), then use RequestType.refresh here to pull '
                'fresh data.\n'
                '3. Search by title (e.g. "zelda" or "mario") across remote or '
                'local sources.\n'
                '4. Toggle Connectivity OFFLINE, boost a score or add a game, '
                'then toggle ONLINE to watch queued writes replay!',
              ),
            ),
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _clientGames.map((game) {
              final inLocal = localItemsById.containsKey(game.id);
              final ttlEntry = hiveTtls[game.id];
              return UnaCard(
                style: const UnaCardTheme(
                  width: 285,
                  padding: EdgeInsets.all(14),
                ),
                child: UnaColumn(
                  gap: GapSize.xs,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UnaRow(
                      gap: GapSize.sm,
                      children: [
                        Text(game.emoji, style: const TextStyle(fontSize: 22)),
                        Expanded(
                          child: Text(
                            game.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.small.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        UnaBadge.secondary(child: Text('${game.rating}')),
                      ],
                    ),
                    Text(
                      '${game.studio} · ${game.releaseYear}',
                      style: theme.textTheme.caption,
                    ),
                    Text(
                      '${game.genre.label} · ${game.platform.label} · '
                      '${game.id}',
                      style: theme.textTheme.caption.copyWith(
                        color: scheme.mutedForeground,
                      ),
                    ),
                    const Gap.xs(),
                    Wrap(
                      spacing: 6,
                      children: [
                        if (inLocal)
                          UnaBadge.outline(
                            backgroundColor: scheme.tint.withValues(
                              alpha: 0.14,
                            ),
                            foregroundColor: scheme.tint,
                            child: const Text('Cached Locally'),
                          ),
                      ],
                    ),
                    if (ttlEntry != null) ...[
                      const Gap.xs(),
                      TtlIndicator(entry: ttlEntry, now: _now),
                    ],
                    const UnaDivider(margin: EdgeInsets.symmetric(vertical: 6)),
                    UnaRow(
                      gap: GapSize.xs,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        UnaTooltip(
                          builder: (_) => const Text(
                            'Calls Repository.getById(id) using the selected '
                            'RequestType, TTL, and allowExpired settings',
                          ),
                          child: UnaButton.ghost(
                            size: UnaButtonSize.sm,
                            onPressed: () => _inspectById(game),
                            child: const Text('getById'),
                          ),
                        ),
                        UnaTooltip(
                          builder: (_) => const Text(
                            'Increments Metascore by +1 (max 100) and saves '
                            'via Repository.setItem (queues for retry when '
                            'Offline or 500 Errors are ON)',
                          ),
                          child: UnaButton.ghost(
                            size: UnaButtonSize.sm,
                            leading: const PhosphorIcon(
                              PhosphorIconsRegular.thumbsUp,
                            ),
                            onPressed: () => _boostRating(game),
                            child: const Text('+1'),
                          ),
                        ),
                        UnaIconButton.ghost(
                          size: UnaButtonSize.sm,
                          tooltip:
                              'Deletes via Repository.deleteItem(id) '
                              '(queues for retry when Offline or 500 Errors '
                              'are ON)',
                          semanticLabel: 'Delete ${game.title}',
                          icon: PhosphorIcon(
                            PhosphorIconsRegular.trash,
                            color: scheme.destructive,
                          ),
                          onPressed: () => _deleteGame(game),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _HorizontalResizeHandle extends StatefulWidget {
  const _HorizontalResizeHandle({
    required this.onDragDelta,
    required this.onDoubleTap,
  });

  final ValueChanged<double> onDragDelta;
  final VoidCallback onDoubleTap;

  @override
  State<_HorizontalResizeHandle> createState() =>
      _HorizontalResizeHandleState();
}

class _HorizontalResizeHandleState extends State<_HorizontalResizeHandle> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final scheme = UnaTheme.of(context).colorScheme;
    final active = _hovered || _dragging;

    return Semantics(
      label: 'Resize sidebar',
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          key: const ValueKey('sidebar-horizontal-resize-handle'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => setState(() => _dragging = true),
          onHorizontalDragUpdate: (details) =>
              widget.onDragDelta(details.delta.dx),
          onHorizontalDragEnd: (_) => setState(() => _dragging = false),
          onHorizontalDragCancel: () => setState(() => _dragging = false),
          onDoubleTap: widget.onDoubleTap,
          child: SizedBox(
            width: 8,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: active ? 2 : 1,
                  color: active ? scheme.primary : scheme.border,
                ),
                Container(
                  width: 4,
                  height: 36,
                  decoration: BoxDecoration(
                    color: active
                        ? scheme.primary
                        : scheme.mutedForeground.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
