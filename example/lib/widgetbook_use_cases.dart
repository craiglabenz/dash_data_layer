import 'package:data_layer/data_layer.dart';
import 'package:example/data/log_store.dart';
import 'package:example/data/searchable_sources.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/widgets/code_preview_panel.dart';
import 'package:example/ui/widgets/game_form.dart';
import 'package:example/ui/widgets/inspector_sidebar.dart';
import 'package:example/ui/widgets/log_panel.dart';
import 'package:example/ui/widgets/source_viewer.dart';
import 'package:example/ui/widgets/ttl_indicator.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: 'Fresh (5m TTL)', type: TtlIndicator)
Widget ttlIndicatorFreshUseCase(BuildContext context) {
  final now = DateTime(2026, 1, 1, 12, 0, 30);
  final secondsRemaining = context.knobs.int.slider(
    label: 'Seconds remaining',
    initialValue: 270,
    min: 0,
    max: 300,
  );
  final entry = CacheTtlEntry(
    cachedAt: now.subtract(Duration(seconds: 300 - secondsRemaining)),
    ttl: const Duration(minutes: 5),
  );
  return Center(
    child: SizedBox(
      width: 260,
      child: UnaCard(
        child: TtlIndicator(entry: entry, now: now),
      ),
    ),
  );
}

@widgetbook.UseCase(name: 'Expired', type: TtlIndicator)
Widget ttlIndicatorExpiredUseCase(BuildContext context) {
  final now = DateTime(2026, 1, 1, 12, 10);
  final entry = CacheTtlEntry(
    cachedAt: DateTime(2026, 1, 1, 12, 0),
    ttl: const Duration(minutes: 5),
  );
  return Center(
    child: SizedBox(
      width: 260,
      child: UnaCard(
        child: TtlIndicator(entry: entry, now: now),
      ),
    ),
  );
}

@widgetbook.UseCase(name: 'No Expiry', type: TtlIndicator)
Widget ttlIndicatorInfiniteUseCase(BuildContext context) {
  final now = DateTime(2026, 1, 1, 12, 0);
  return Center(
    child: SizedBox(
      width: 260,
      child: UnaCard(
        child: TtlIndicator(
          entry: CacheTtlEntry(cachedAt: now, ttl: null),
          now: now,
        ),
      ),
    ),
  );
}

@widgetbook.UseCase(name: 'Create New Game', type: GameForm)
Widget gameFormCreateUseCase(BuildContext context) {
  return Center(
    child: SizedBox(
      width: 720,
      child: UnaCard(
        title: const Text('Save a New Game'),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: GameForm(
            submitLabel: 'Save via Client',
            onSubmit: (_) async {},
          ),
        ),
      ),
    ),
  );
}

@widgetbook.UseCase(name: 'Edit Existing Game', type: GameForm)
Widget gameFormEditUseCase(BuildContext context) {
  return Center(
    child: SizedBox(
      width: 720,
      child: UnaCard(
        title: const Text('Edit Existing Game'),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: GameForm(
            initialGame: seedVideoGames.first,
            submitLabel: 'Update on Server DB',
            onSubmit: (_) async {},
          ),
        ),
      ),
    ),
  );
}

@widgetbook.UseCase(name: 'Populated Log', type: OperationLogPanel)
Widget operationLogPanelUseCase(BuildContext context) {
  final store = OperationLogStore()
    ..log(LogCategory.server, 'Remote GET /games → 24 records')
    ..log(
      LogCategory.connectivity,
      'Fake connectivity toggled OFFLINE — remote ops will fail & queue',
      isError: true,
    )
    ..log(
      LogCategory.retry,
      'Queued setItem("Offline Quest") [Hive (durable)] — saved for reconnect',
      detail: 'reason=connectivity, attempt=#0',
    )
    ..log(
      LogCategory.retry,
      'Connectivity restored! Replaying 1 queued operation in chronological order',
    );
  return SizedBox(
    width: 420,
    height: 600,
    child: OperationLogPanel(logStore: store),
  );
}

@widgetbook.UseCase(name: 'Local Hive Source', type: SourceViewer)
Widget sourceViewerLocalUseCase(BuildContext context) {
  final now = DateTime.now();
  final cached = seedVideoGames.take(4).toList();
  final byId = {for (final g in cached) g.id!: g};
  final ttls = {
    for (final g in cached)
      g.id!: CacheTtlEntry(
        cachedAt: now.subtract(const Duration(seconds: 42)),
        ttl: const Duration(minutes: 5),
      ),
  };
  return SourceViewer(
    title: 'Local Cache (HiveSource)',
    subtitle: 'Durable local storage (IndexedDB on web / disk on native)',
    icon: PhosphorIconsRegular.database,
    accentColor: UnaTheme.of(context).colorScheme.tint,
    items: cached,
    localItemsById: byId,
    serverItems: seedVideoGames,
    isServer: false,
    now: now,
    ttlEntries: ttls,
    onSearchByTitle: (q) async => cached
        .where((g) => g.title.toLowerCase().contains(q.trim().toLowerCase()))
        .toList(),
    onClear: () {},
  );
}

@widgetbook.UseCase(name: 'Simulated Server Source', type: SourceViewer)
Widget sourceViewerServerUseCase(BuildContext context) {
  final now = DateTime.now();
  final cached = seedVideoGames.take(3).toList();
  final localById = {
    cached[0].id!: cached[0].copyWith(rating: 80), // Stale locally!
    cached[1].id!: cached[1],
    cached[2].id!: cached[2],
  };
  return SourceViewer(
    title: 'Simulated Server (Hive-backed Remote)',
    subtitle: 'Hive-backed LocalSource masquerading as SourceType.remote',
    icon: PhosphorIconsRegular.cloud,
    accentColor: UnaTheme.of(context).colorScheme.primary,
    items: seedVideoGames,
    localItemsById: localById,
    serverItems: seedVideoGames,
    isServer: true,
    now: now,
    onSearchByTitle: (q) async => seedVideoGames
        .where((g) => g.title.toLowerCase().contains(q.trim().toLowerCase()))
        .toList(),
    onAddServerRecord: (_) async {},
    onUpdateServerRecord: (_) async {},
  );
}

@widgetbook.UseCase(name: 'Default (5m TTL)', type: CodePreviewPanel)
Widget codePreviewDefaultUseCase(BuildContext context) {
  return SizedBox(
    width: 400,
    height: 260,
    child: CodePreviewPanel(
      details: RequestDetails(ttl: const Duration(minutes: 5)),
    ),
  );
}

@widgetbook.UseCase(name: 'Full Query (allowExpired)', type: CodePreviewPanel)
Widget codePreviewFullUseCase(BuildContext context) {
  return SizedBox(
    width: 400,
    height: 320,
    child: CodePreviewPanel(
      details: RequestDetails(
        requestType: .refresh,
        filter: const GameFilter(
          titleQuery: 'zelda',
          genre: .rpg,
          platform: .switchConsole,
        ),
        pagination: Pagination.page(2, pageSize: 6),
        ttl: const Duration(seconds: 30),
        allowExpired: true,
      ),
    ),
  );
}

@widgetbook.UseCase(name: 'Collapsible Code + Logs', type: InspectorSidebar)
Widget inspectorSidebarUseCase(BuildContext context) {
  final store = OperationLogStore()
    ..log(LogCategory.operation, 'Repository.getItems(requestType: global)')
    ..log(LogCategory.server, 'Remote GET /games → 24 records');
  return SizedBox(
    width: 400,
    height: 700,
    child: InspectorSidebar(
      details: RequestDetails(
        requestType: .local,
        filter: const GameFilter(titleQuery: 'mario', genre: .platformer),
        ttl: const Duration(minutes: 5),
        allowExpired: true,
      ),
      logStore: store,
    ),
  );
}
