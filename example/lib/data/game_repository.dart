import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:example/data/fake_connectivity_service.dart';
import 'package:example/data/log_store.dart';
import 'package:example/data/searchable_sources.dart';
import 'package:example/data/simulated_server_source.dart';
import 'package:example/models/video_game.dart';
import 'package:flutter/foundation.dart';

/// Subclass of [DefaultRetryPolicy] that surfaces retry lifecycle events into
/// [OperationLogStore] and notifies UI observers whenever the pending retry
/// queue changes.
class ObservableRetryPolicy extends DefaultRetryPolicy<VideoGame> {
  ObservableRetryPolicy({
    required super.maxRetries,
    super.maxWait,
    required super.readsPersistence,
    required super.writesPersistence,
    required this.logStore,
    required this.onRetryStateChanged,
  }) {
    _emitSub = onRetryOperation().listen((op) {
      logStore.log(
        LogCategory.retry,
        'Backoff timer fired — retrying ${_describeOp(op)} '
        '(attempt #${op.attemptNumber})',
      );
      onRetryStateChanged();
    });
  }

  final OperationLogStore logStore;
  final VoidCallback onRetryStateChanged;
  StreamSubscription<Operation<VideoGame>>? _emitSub;

  final _pendingById = <String, Operation<VideoGame>>{};

  List<Operation<VideoGame>> get pendingOperations =>
      List.unmodifiable(_pendingById.values);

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

  @override
  Future<void> storeOperationForRetry(
    Operation<VideoGame> operation,
    FailureReason reason,
  ) async {
    _pendingById[operation.operationId] = operation;
    final persistenceLabel = operation.isRead ? 'InMemory' : 'Hive (durable)';
    final mode = reason == FailureReason.connectivity
        ? 'saved for reconnect'
        : 'scheduled with exponential backoff';
    logStore.log(
      LogCategory.retry,
      'Queued ${_describeOp(operation)} [$persistenceLabel] — $mode',
      detail: 'reason=${reason.name}, attempt=#${operation.attemptNumber}',
    );
    await super.storeOperationForRetry(operation, reason);
    onRetryStateChanged();
  }

  @override
  Future<List<Operation<VideoGame>>> onReconnected() async {
    final ops = await super.onReconnected();
    if (ops.isNotEmpty) {
      logStore.log(
        LogCategory.retry,
        'Connectivity restored! Replaying ${ops.length} queued '
        'operation${ops.length == 1 ? '' : 's'} in chronological order',
        detail: ops.map(_describeOp).join(', '),
      );
    }
    onRetryStateChanged();
    return ops;
  }

  @override
  Future<void> markComplete(Operation<VideoGame> operation) async {
    final removed = _pendingById.remove(operation.operationId);
    await super.markComplete(operation);
    if (removed != null) {
      logStore.log(
        LogCategory.retry,
        'Completed & cleared retry for ${_describeOp(operation)}',
        detail: 'Removed from durable retry persistence via markComplete()',
      );
    }
    onRetryStateChanged();
  }

  @override
  Future<void> close() async {
    await _emitSub?.cancel();
    await super.close();
  }
}

/// Complete 3-tier [Repository] for [VideoGame]s:
///   L1: [LocalMemorySource] (RAM cache)
///   L2: [HiveSource] (IndexedDB / Disk cache)
///   L3: [SimulatedServerSource] (RemoteMemorySource seeded with 24 games)
class GameRepository extends Repository<VideoGame> with ChangeNotifier {
  GameRepository._({
    required SourceList<VideoGame> sourceList,
    required this.memorySource,
    required this.hiveSource,
    required this.serverSource,
    required this.connectivityService,
    required this.retryPolicy,
    required this.logStore,
  }) : super(sourceList);

  /// Default TTL applied to cached items from remote fetches (5 minutes).
  static const defaultCacheTtl = Duration(minutes: 5);

  factory GameRepository.create({
    required Future<void> hiveInit,
    required OperationLogStore logStore,
  }) {
    final bindings = VideoGame.bindings;
    final connectivityService = ToggleableConnectivityService(logStore);
    final memorySource = SearchableMemorySource(
      bindings: bindings,
      ttl: defaultCacheTtl,
    );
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

    final writesPersistence = HiveOperationsPersistence<VideoGame>(
      name: 'arcade_vault_write_retries',
      hiveInit: hiveInit,
      bindings: bindings,
      maxWait: const Duration(seconds: 8),
    );

    final retryPolicy = ObservableRetryPolicy(
      maxRetries: 3,
      maxWait: const Duration(seconds: 8),
      readsPersistence: InMemoryOperationPersistence<VideoGame>(),
      writesPersistence: writesPersistence,
      logStore: logStore,
      onRetryStateChanged: () => repo._notify(),
    );

    final sourceList = SourceList<VideoGame>(
      bindings: bindings,
      sources: [memorySource, hiveSource, serverSource],
      connectivityService: connectivityService,
      retryPolicy: retryPolicy,
    );

    repo = GameRepository._(
      sourceList: sourceList,
      memorySource: memorySource,
      hiveSource: hiveSource,
      serverSource: serverSource,
      connectivityService: connectivityService,
      retryPolicy: retryPolicy,
      logStore: logStore,
    );
    return repo;
  }

  final SearchableMemorySource memorySource;
  final SearchableHiveSource hiveSource;
  final SimulatedServerSource serverSource;
  final ToggleableConnectivityService connectivityService;
  final ObservableRetryPolicy retryPolicy;
  final OperationLogStore logStore;

  Map<String, CacheTtlEntry> get memoryTtlEntries => memorySource.ttlEntries;
  Map<String, CacheTtlEntry> get hiveTtlEntries => hiveSource.ttlEntries;

  void _notify() {
    notifyListeners();
  }

  Future<void> initializeAndSeed() async {
    await serverSource.seedIfEmpty(seedVideoGames);
    await ready;
    notifyListeners();
  }

  /// Nukes all local caches (L1 Memory, L2 Hive), the simulated remote Hive
  /// database (L3), and any pending retries, then re-seeds the initial
  /// fixtures.
  Future<void> resetAllData() async {
    for (final op in retryPolicy.pendingOperations) {
      await retryPolicy.markComplete(op);
    }
    final savedWrites = await retryPolicy.writesPersistence
        .getSavedOperations();
    for (final op in savedWrites) {
      await retryPolicy.writesPersistence.markComplete(op);
    }
    await Future.wait([
      memorySource.clear(),
      hiveSource.clear(),
      serverSource.clear(),
    ]);
    await serverSource.seedIfEmpty(seedVideoGames);
    logStore.log(
      LogCategory.source,
      'RESET: Cleared L1 Memory, L2 Hive, L3 Server DB, and queued retries; '
      're-seeded ${seedVideoGames.length} fixtures',
    );
    notifyListeners();
  }

  /// Independently inspects L1 Memory cache without going through [SourceList].
  Future<List<VideoGame>> inspectMemoryCache() async {
    final result = await memorySource.getItems(
      ReadListOperation<VideoGame>(
        operationId: 'inspect-memory',
        details: RequestDetails(requestType: .allLocal, allowExpired: true),
        createdAt: getTime(),
      ),
    );
    if (result case ReadListSuccess<VideoGame>(:final items)) {
      return items.toList()
        ..sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
    }
    return const [];
  }

  /// Independently inspects L2 Hive cache without going through [SourceList].
  Future<List<VideoGame>> inspectHiveCache() async {
    final result = await hiveSource.getItems(
      ReadListOperation<VideoGame>(
        operationId: 'inspect-hive',
        details: RequestDetails(requestType: .allLocal, allowExpired: true),
        createdAt: getTime(),
      ),
    );
    if (result case ReadListSuccess<VideoGame>(:final items)) {
      return items.toList()
        ..sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
    }
    return const [];
  }

  /// Independently inspects L3 Simulated Server database.
  Future<List<VideoGame>> inspectServerDatabase() =>
      serverSource.inspectAllRecords();

  Future<void> clearMemoryCache() async {
    await memorySource.clear();
    logStore.log(
      LogCategory.source,
      'Cleared L1 LocalMemorySource cache',
    );
    notifyListeners();
  }

  Future<void> clearHiveCache() async {
    await hiveSource.clear();
    logStore.log(
      LogCategory.source,
      'Cleared L2 HiveSource cache',
    );
    notifyListeners();
  }

  Future<void> clearAllLocalCaches() async {
    await clear();
    logStore.log(
      LogCategory.source,
      'Cleared ALL local caches (L1 Memory + L2 Hive)',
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

  Future<List<VideoGame>> fetchGames({
    required RequestDetails details,
  }) async {
    logStore.log(
      LogCategory.operation,
      'Repository.getItems(requestType: ${details.requestType.name})',
      detail:
          'filter=${details.filter ?? 'none'}, '
          'page=${details.pagination?.page ?? 'all'}, '
          'ttl=${details.ttl?.inSeconds != null ? '${details.ttl!.inSeconds}s' : 'none'}, '
          'allowExpired=${details.allowExpired ?? false}',
    );
    final items = await getItems(details: details);
    logStore.log(
      LogCategory.operation,
      'Repository.getItems → returned ${items.length} games',
    );
    notifyListeners();
    return items;
  }

  Future<VideoGame?> fetchGameById(
    String id, {
    required RequestDetails details,
  }) async {
    logStore.log(
      LogCategory.operation,
      'Repository.getById("$id", requestType: ${details.requestType.name})',
    );
    final item = await getById(id, details: details);
    logStore.log(
      LogCategory.operation,
      item != null
          ? 'Repository.getById("$id") → "${item.title}"'
          : 'Repository.getById("$id") → null (not found or offline)',
      isError: item == null,
    );
    notifyListeners();
    return item;
  }

  Future<(List<VideoGame>, Set<String>)> fetchGamesByIds(
    Set<String> ids, {
    required RequestDetails details,
  }) async {
    logStore.log(
      LogCategory.operation,
      'Repository.getByIds(${ids.join(", ")}, '
      'requestType: ${details.requestType.name})',
    );
    final result = await getByIds(ids, details: details);
    logStore.log(
      LogCategory.operation,
      'Repository.getByIds → ${result.$1.length} found, '
      '${result.$2.length} missing',
      detail: result.$2.isEmpty ? null : 'missingIds: ${result.$2.join(", ")}',
      isError: result.$2.isNotEmpty,
    );
    notifyListeners();
    return result;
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
    await ready;
    final result = await sourceList.deleteItem(
      DeleteOperation<VideoGame>(
        operationId: generateOperationId(),
        itemId: id,
        details: RequestDetails.write(),
        createdAt: getTime(),
      ),
    );
    final deleted = result is DeleteSuccess<VideoGame>;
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
    await sourceList.close();
    await retryPolicy.close();
    connectivityService.dispose();
    super.dispose();
  }
}
