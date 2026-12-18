import 'package:example/data/log_store.dart';
import 'package:example/data/searchable_sources.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/widgets/game_form.dart';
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

@widgetbook.UseCase(name: 'Local Memory Source', type: SourceViewer)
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
    title: 'L1: LocalMemorySource',
    subtitle: 'Fast in-memory RAM cache (cleared on app restart)',
    icon: PhosphorIconsRegular.cpu,
    accentColor: UnaTheme.of(context).colorScheme.success,
    items: cached,
    memoryItemsById: byId,
    hiveItemsById: byId,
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
  final memById = {
    cached[0].id!: cached[0].copyWith(rating: 80), // Stale locally!
    cached[1].id!: cached[1],
  };
  final hiveById = {for (final g in cached) g.id!: g};
  return SourceViewer(
    title: 'L3: Simulated Server (Hive-backed Remote)',
    subtitle: 'Hive-backed LocalSource masquerading as SourceType.remote',
    icon: PhosphorIconsRegular.cloud,
    accentColor: UnaTheme.of(context).colorScheme.primary,
    items: seedVideoGames,
    memoryItemsById: memById,
    hiveItemsById: hiveById,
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
