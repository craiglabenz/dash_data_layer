import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:example/data/log_store.dart';
import 'package:example/data/searchable_sources.dart';
import 'package:example/models/video_game.dart';

/// A Hive-backed [LocalSource] that masquerades as [SourceType.remote],
/// persisting the simulated backend database across page reloads and app
/// restarts.
class SimulatedServerSource extends SearchableHiveSource {
  SimulatedServerSource({
    required super.bindings,
    required super.hiveInit,
    required super.boxName,
    required this.logStore,
    this.simulatedLatency = const Duration(milliseconds: 180),
    this.onDataChanged,
  }) : super.withCustomExpiry(
         itemsExpiryCache: HiveCache<DateTime>(
           '${boxName}_items_expiry',
           hiveInit,
         ),
         ttl: null,
       );

  /// This lie is the whole point of this class: it uses local Hive storage
  /// under the hood while telling [SourceList] that it is a remote source.
  @override
  SourceType get sourceType => .remote;

  final OperationLogStore logStore;
  final Duration simulatedLatency;
  final void Function()? onDataChanged;

  /// When `true`, all simulated remote operations fail with
  /// [FailureReason.serverError] so users can observe exponential backoff
  /// retry scheduling.
  bool simulateServerError = false;

  /// Seeds [games] only if the simulated remote database is currently empty
  /// (i.e. first visit or after a full reset).
  Future<void> seedIfEmpty(List<VideoGame> games) async {
    final existing = await inspectAllRecords();
    if (existing.isNotEmpty) {
      logStore.log(
        LogCategory.server,
        'Loaded ${existing.length} persisted records from simulated remote '
        'Hive DB (skipping fixture seed)',
      );
      return;
    }
    final now = DateTime.now().toUtc();
    for (final game in games) {
      await super.setItem(
        WriteOperation<VideoGame>(
          operationId: 'seed-${game.id}',
          details: RequestDetails(requestType: .global),
          item: game,
          createdAt: now,
        ),
      );
    }
    logStore.log(
      LogCategory.server,
      'Seeded simulated remote Hive database with ${games.length} video games',
    );
  }

  /// Directly inserts a record into the simulated remote database to represent
  /// another client saving new data that our local caches haven't seen yet.
  Future<VideoGame> addServerOnlyRecord(VideoGame game) async {
    final saved = game.id != null
        ? game
        : (bindings as CreationBindings<VideoGame>).save(game);
    await super.setItem(
      WriteOperation<VideoGame>(
        operationId: 'other-client-${saved.id}',
        details: RequestDetails(requestType: .global),
        item: saved,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    logStore.log(
      LogCategory.server,
      'Another client added "${saved.title}" (${saved.id}) directly to Server',
      detail: 'Not in L1 Memory or L2 Hive caches yet.',
    );
    onDataChanged?.call();
    return saved;
  }

  /// Directly updates an existing record in the simulated remote database to
  /// represent another client modifying data — making any cached local copies
  /// stale until refreshed or TTL expires.
  Future<VideoGame> updateServerOnlyRecord(VideoGame game) async {
    assert(game.id != null, 'updateServerOnlyRecord requires an existing id');
    await super.setItem(
      WriteOperation<VideoGame>(
        operationId: 'other-client-edit-${game.id}',
        details: RequestDetails(requestType: .global),
        item: game,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    logStore.log(
      LogCategory.server,
      'Another client modified "${game.title}" (${game.id}) directly on Server',
      detail:
          'Local L1/L2 caches still hold the previous version until refreshed '
          'or TTL expires.',
    );
    onDataChanged?.call();
    return game;
  }

  /// Inspects all records currently stored on the simulated server without
  /// triggering latency, error injection, or client-side caching.
  Future<List<VideoGame>> inspectAllRecords() async {
    final result = await super.getItems(
      ReadListOperation<VideoGame>(
        operationId: 'inspect-server',
        details: RequestDetails(requestType: .allLocal, allowExpired: true),
        createdAt: DateTime.now().toUtc(),
      ),
    );
    if (result case ReadListSuccess<VideoGame>(:final items)) {
      final list = items.toList()
        ..sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
      return list;
    }
    return const [];
  }

  Future<void> _delay() async {
    if (simulatedLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLatency);
    }
  }

  @override
  Future<ReadResult<VideoGame>> getById(
    ReadOperation<VideoGame> operation,
  ) async {
    await _delay();
    if (simulateServerError) {
      logStore.log(
        LogCategory.server,
        '500 Server Error on getById(${operation.itemId})',
        detail: 'Simulated server error toggle is ON',
        isError: true,
      );
      return const ReadFailure<VideoGame>(
        FailureReason.serverError,
        'Simulated 500 Internal Server Error',
      );
    }
    final result = await super.getById(operation);
    logStore.log(
      LogCategory.server,
      'Remote GET /games/${operation.itemId}',
      detail: result is ReadSuccess<VideoGame> && result.item != null
          ? 'Found "${result.item!.title}"'
          : 'Not found',
    );
    return result;
  }

  @override
  Future<ReadListResult<VideoGame>> getByIds(
    ReadByIdsOperation<VideoGame> operation,
  ) async {
    await _delay();
    if (simulateServerError) {
      logStore.log(
        LogCategory.server,
        '500 Server Error on getByIds(${operation.itemIds.length} ids)',
        detail: 'Simulated server error toggle is ON',
        isError: true,
      );
      return const ReadListFailure<VideoGame>(
        FailureReason.serverError,
        'Simulated 500 Internal Server Error',
      );
    }
    final result = await super.getByIds(operation);
    if (result is ReadListSuccess<VideoGame>) {
      logStore.log(
        LogCategory.server,
        'Remote GET /games?ids=${operation.itemIds.join(",")}',
        detail:
            'Returned ${result.items.length} items '
            '(${result.missingItemIds.length} missing)',
      );
    }
    return result;
  }

  @override
  Future<ReadListResult<VideoGame>> getItems(
    ReadListOperation<VideoGame> operation,
  ) async {
    await _delay();
    if (simulateServerError) {
      logStore.log(
        LogCategory.server,
        '500 Server Error on getItems',
        detail: 'Simulated server error toggle is ON',
        isError: true,
      );
      return const ReadListFailure<VideoGame>(
        FailureReason.serverError,
        'Simulated 500 Internal Server Error',
      );
    }

    var all = await inspectAllRecords();
    final filter = operation.details.filter;
    if (filter is GameFilter) {
      all = all.where(filter.matches).toList();
    }

    final pagination = operation.details.pagination;
    final totalFiltered = all.length;
    if (pagination != null && pagination.page != null) {
      final pageSize = pagination.pageSize ?? Pagination.defaultPageSize;
      final start = (pagination.page! - 1) * pageSize;
      if (start >= all.length) {
        all = const [];
      } else {
        final end = (start + pageSize).clamp(0, all.length);
        all = all.sublist(start, end);
      }
    }

    logStore.log(
      LogCategory.server,
      'Remote GET /games → ${all.length} of $totalFiltered matching records',
      detail:
          'filter=${filter ?? 'none'}, '
          'page=${pagination?.page ?? 'all'} '
          '(attempt #${operation.attemptNumber})',
    );

    return ReadListResult<VideoGame>.fromList(
      all,
      operation.details,
      const <String>{},
      bindings.getId,
    );
  }

  @override
  Future<WriteResult<VideoGame>> setItem(
    WriteOperation<VideoGame> operation,
  ) async {
    await _delay();
    if (simulateServerError) {
      logStore.log(
        LogCategory.server,
        '500 Server Error on setItem("${operation.item.title}")',
        detail: 'Attempt #${operation.attemptNumber} — will trigger backoff',
        isError: true,
      );
      return const WriteFailure<VideoGame>(
        FailureReason.serverError,
        'Simulated 500 Internal Server Error',
      );
    }
    final result = await super.setItem(operation);
    if (result is WriteSuccess<VideoGame>) {
      logStore.log(
        LogCategory.server,
        'Remote PUT /games/${result.item.id} ("${result.item.title}")',
        detail: operation.attemptNumber > 0
            ? 'Succeeded on retry attempt #${operation.attemptNumber}!'
            : 'Saved on first attempt',
      );
      onDataChanged?.call();
    }
    return result;
  }

  @override
  Future<DeleteResult<VideoGame>> deleteItem(
    DeleteOperation<VideoGame> operation,
  ) async {
    await _delay();
    if (simulateServerError) {
      logStore.log(
        LogCategory.server,
        '500 Server Error on deleteItem(${operation.itemId})',
        detail: 'Attempt #${operation.attemptNumber} — will trigger backoff',
        isError: true,
      );
      return const DeleteFailure<VideoGame>(
        FailureReason.serverError,
        'Simulated 500 Internal Server Error',
      );
    }
    final result = await super.deleteItem(operation);
    logStore.log(
      LogCategory.server,
      'Remote DELETE /games/${operation.itemId}',
      detail: operation.attemptNumber > 0
          ? 'Succeeded on retry attempt #${operation.attemptNumber}!'
          : 'Deleted on first attempt',
    );
    onDataChanged?.call();
    return result;
  }
}
