import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:example/data/fake_connectivity_service.dart';
import 'package:example/data/log_store.dart';
import 'package:example/data/searchable_sources.dart';
import 'package:example/data/simulated_server_source.dart';
import 'package:example/models/video_game.dart';
import 'package:flutter/foundation.dart';

/// 2-tier [Repository] for [VideoGame]s:
///   Local: [SearchableHiveSource] (IndexedDB / Disk cache)
///   Remote: [SimulatedServerSource] (Hive-backed fake remote DB seeded with 24 games)
class GameRepository extends Repository<VideoGame> with ChangeNotifier {
  GameRepository._({
    required SourceList<VideoGame> sourceList,
    required this.hiveSource,
    required this.serverSource,
    required this.connectivityService,
    required this.retryPolicy,
    required this.logStore,
  }) : super(sourceList) {
    _retryEventSub = retryPolicy.events.listen(_handleRetryEvent);
  }

  /// Default TTL applied to cached items from remote fetches (5 minutes).
  static const defaultCacheTtl = Duration(minutes: 5);

  factory GameRepository.create({
    required Future<void> hiveInit,
    required OperationLogStore logStore,
  }) {
    final bindings = VideoGame.bindings;
    final connectivityService = ToggleableConnectivityService(logStore);
    final hiveSource = SearchableHiveSource(
      bindings: bindings,
      hiveInit: hiveInit,
      boxName: 'arcade_vault_games',
      ttl: defaultCacheTtl,
    );

    late final GameRepository repo;

    final serverSource = SimulatedServerSource(
      bindings: bindings,
      hiveInit: hiveInit,
      boxName: 'arcade_vault_remote_server',
      logStore: logStore,
      onDataChanged: () => repo._notify(),
    );

    final retryPolicy = DefaultRetryPolicy<VideoGame>(
      maxRetries: 3,
      maxWait: const Duration(seconds: 8),
      readsPersistence: InMemoryOperationPersistence<VideoGame>(),
      writesPersistence: HiveOperationsPersistence<VideoGame>(
        name: 'arcade_vault_write_retries',
        hiveInit: hiveInit,
        bindings: bindings,
        maxWait: const Duration(seconds: 8),
      ),
    );

    final sourceList = SourceList<VideoGame>(
      bindings: bindings,
      sources: [hiveSource, serverSource],
      connectivityService: connectivityService,
      retryPolicy: retryPolicy,
    );

    repo = GameRepository._(
      sourceList: sourceList,
      hiveSource: hiveSource,
      serverSource: serverSource,
      connectivityService: connectivityService,
      retryPolicy: retryPolicy,
      logStore: logStore,
    );
    return repo;
  }

  final SearchableHiveSource hiveSource;
  final SimulatedServerSource serverSource;
  final ToggleableConnectivityService connectivityService;
  final DefaultRetryPolicy<VideoGame> retryPolicy;
  final OperationLogStore logStore;
  late final StreamSubscription<RetryEvent<VideoGame>> _retryEventSub;

  Map<String, CacheTtlEntry> get hiveTtlEntries => hiveSource.ttlEntries;

  void _notify() {
    notifyListeners();
  }

  static String _describeOp(Operation<VideoGame> op) => switch (op) {
    ReadOperation<VideoGame>(:final itemId) => 'getById($itemId)',
    ReadListOperation<VideoGame>() => 'getItems()',
    ReadByIdsOperation<VideoGame>(:final itemIds) =>
      'getByIds(${itemIds.length} ids)',
    WriteOperation<VideoGame>(:final item) => 'setItem("${item.title}")',
    WriteListOperation<VideoGame>(:final items) =>
      'setItems(${items.length} items)',
    DeleteOperation<VideoGame>(:final itemId) => 'deleteItem($itemId)',
    DeleteListOperation<VideoGame>() => 'deleteItems()',
    SendMessageOperation<VideoGame>() => 'sendMessage()',
    WatchOperation<VideoGame>(:final itemId) => 'watch($itemId)',
    WatchListOperation<VideoGame>() => 'watchList()',
    WatchByIdsOperation<VideoGame>(:final itemIds) =>
      'watchByIds(${itemIds.length} ids)',
  };

  void _handleRetryEvent(RetryEvent<VideoGame> event) {
    switch (event) {
      case RetryQueuedEvent<VideoGame>(:final operation, :final reason):
        final persistenceLabel = operation.isRead
            ? 'InMemory'
            : 'Hive (durable)';
        final mode = reason == FailureReason.connectivity
            ? 'saved for reconnect'
            : 'scheduled with exponential backoff';
        logStore.log(
          LogCategory.retry,
          'Queued ${_describeOp(operation)} [$persistenceLabel] — $mode',
          detail: 'reason=${reason.name}, attempt=#${operation.attemptNumber}',
        );
      case RetryReconnectingEvent<VideoGame>(:final operations):
        logStore.log(
          LogCategory.retry,
          'Connectivity restored! Replaying ${operations.length} queued '
          'operation${operations.length == 1 ? '' : 's'} in chronological order',
          detail: operations.map(_describeOp).join(', '),
        );
      case RetryTriggeredEvent<VideoGame>(:final operation):
        logStore.log(
          LogCategory.retry,
          'Backoff timer fired — retrying ${_describeOp(operation)} '
          '(attempt #${operation.attemptNumber})',
        );
      case RetryCompletedEvent<VideoGame>(:final operation):
        logStore.log(
          LogCategory.retry,
          'Completed & cleared retry for ${_describeOp(operation)}',
          detail: 'Removed from durable retry persistence via markComplete()',
        );
      case RetryClearedEvent<VideoGame>():
        logStore.log(
          LogCategory.retry,
          'Cleared all pending retries',
        );
    }
    notifyListeners();
  }

  Future<void> initializeAndSeed() async {
    await serverSource.seedIfEmpty(seedVideoGames);
    await ready;
    notifyListeners();
  }

  /// Nukes the local Hive cache, the simulated remote Hive database, and any
  /// pending retries, then re-seeds the initial fixtures.
  Future<void> resetAllData() async {
    await Future.wait([
      retryPolicy.clear(),
      hiveSource.clear(),
      serverSource.clear(),
    ]);
    await serverSource.seedIfEmpty(seedVideoGames);
    logStore.log(
      LogCategory.source,
      'RESET: Cleared Local Hive cache, Server DB, and queued retries; '
      're-seeded ${seedVideoGames.length} fixtures',
    );
    notifyListeners();
  }

  /// Independently inspects the Local Hive cache without going through
  /// [SourceList].
  Future<List<VideoGame>> inspectHiveCache() async {
    final result = await hiveSource.getItems(
      ReadListOperation<VideoGame>(
        operationId: 'inspect-hive',
        details: RequestDetails(requestType: .allLocal, allowExpired: true),
        createdAt: getTime(),
      ),
    );
    if (result case ReadListSuccess<VideoGame>(:final items)) {
      final sorted = items.toList()
        ..sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
      await hiveSource.syncPersistedExpiries(
        sorted.map((g) => g.id).whereType<String>(),
      );
      return sorted;
    }
    return const [];
  }

  /// Independently inspects the Simulated Server database.
  Future<List<VideoGame>> inspectServerDatabase() =>
      serverSource.inspectAllRecords();

  Future<void> clearHiveCache() async {
    await hiveSource.clear();
    logStore.log(
      LogCategory.source,
      'Cleared Local Hive cache',
    );
    notifyListeners();
  }

  void setSimulateServerError(bool enabled) {
    serverSource.simulateServerError = enabled;
    logStore.log(
      LogCategory.server,
      enabled
          ? 'Simulated Server 500 Errors ENABLED'
          : 'Simulated Server 500 Errors DISABLED',
      isError: enabled,
    );
    notifyListeners();
  }

  Future<(List<VideoGame> items, bool isStale)> fetchGames({
    required RequestDetails details,
  }) async {
    logStore.log(
      LogCategory.operation,
      details.allowExpired == true
          ? 'Repository.getItemsAllowExpired(requestType: ${details.requestType.name})'
          : 'Repository.getItems(requestType: ${details.requestType.name})',
      detail:
          'filter=${details.filter ?? 'none'}, '
          'page=${details.pagination?.page ?? 'all'}, '
          'ttl=${details.ttl?.inSeconds != null ? '${details.ttl!.inSeconds}s' : 'none'}, '
          'allowExpired=${details.allowExpired ?? false}',
    );
    final (items, isStale) = details.allowExpired == true
        ? await getItemsAllowExpired(details: details)
        : (await getItems(details: details), false);
    logStore.log(
      LogCategory.operation,
      'Repository.getItems → returned ${items.length} games'
      '${isStale ? ' (STALE)' : ''}',
    );
    notifyListeners();
    return (items, isStale);
  }

  Future<(VideoGame? item, bool isStale)> fetchGameById(
    String id, {
    required RequestDetails details,
  }) async {
    logStore.log(
      LogCategory.operation,
      details.allowExpired == true
          ? 'Repository.getByIdAllowExpired("$id", requestType: ${details.requestType.name})'
          : 'Repository.getById("$id", requestType: ${details.requestType.name})',
    );
    final (item, isStale) = details.allowExpired == true
        ? await getByIdAllowExpired(id, details: details)
        : (await getById(id, details: details), false);
    logStore.log(
      LogCategory.operation,
      item != null
          ? 'Repository.getById("$id") → "${item.title}"'
                '${isStale ? ' (STALE)' : ''}'
          : 'Repository.getById("$id") → null (not found or offline)',
      isError: item == null,
    );
    notifyListeners();
    return (item, isStale);
  }

  Future<(List<VideoGame> items, Set<String> missingIds, bool isStale)>
  fetchGamesByIds(
    Set<String> ids, {
    required RequestDetails details,
  }) async {
    logStore.log(
      LogCategory.operation,
      details.allowExpired == true
          ? 'Repository.getByIdsAllowExpired(${ids.join(", ")}, '
                'requestType: ${details.requestType.name})'
          : 'Repository.getByIds(${ids.join(", ")}, '
                'requestType: ${details.requestType.name})',
    );
    final List<VideoGame> items;
    final Set<String> missingIds;
    final bool isStale;
    if (details.allowExpired == true) {
      (items, missingIds, isStale) = await getByIdsAllowExpired(
        ids,
        details: details,
      );
    } else {
      (items, missingIds) = await getByIds(ids, details: details);
      isStale = false;
    }
    logStore.log(
      LogCategory.operation,
      'Repository.getByIds → ${items.length} found, '
      '${missingIds.length} missing${isStale ? ' (STALE)' : ''}',
      detail: missingIds.isEmpty ? null : 'missingIds: ${missingIds.join(", ")}',
      isError: missingIds.isNotEmpty,
    );
    notifyListeners();
    return (items, missingIds, isStale);
  }

  Future<VideoGame?> saveGame(
    VideoGame game, {
    RequestDetails? details,
  }) async {
    final effectiveDetails = details ?? RequestDetails.write();
    logStore.log(
      LogCategory.operation,
      'Repository.setItem("${game.title}")',
      detail:
          'id=${game.id ?? '(new)'}, '
          'ttl=${effectiveDetails.ttl?.inSeconds != null ? '${effectiveDetails.ttl!.inSeconds}s' : 'none'}',
    );
    final saved = await setItem(game, details: effectiveDetails);
    logStore.log(
      LogCategory.operation,
      saved != null
          ? 'Repository.setItem → saved "${saved.title}" (${saved.id})'
          : 'Repository.setItem → failed (queued for retry if eligible)',
      isError: saved == null,
    );
    notifyListeners();
    return saved;
  }

  Future<bool> removeGame(String id) async {
    logStore.log(
      LogCategory.operation,
      'Repository.deleteItem("$id")',
    );
    final deleted = await deleteItem(id);
    logStore.log(
      LogCategory.operation,
      deleted
          ? 'Repository.deleteItem("$id") → deleted'
          : 'Repository.deleteItem("$id") → failed (queued for retry if eligible)',
      isError: !deleted,
    );
    notifyListeners();
    return deleted;
  }

  Future<void> disposeResources() async {
    await _retryEventSub.cancel();
    await close();
    connectivityService.dispose();
    super.dispose();
  }
}
