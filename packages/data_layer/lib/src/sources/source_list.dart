import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:logging/logging.dart';

/// {@template SourceList}
/// Data component which iteratively asks individual sources for an object.
///
/// Sources that originally fail to yield an object have it cached if a fallback
/// source is able to yield it. [SourceList] should rarely be subclassed, as all
/// of its operations are intended to be completely uniform across data types.
/// If you are tempted to subclass [SourceList], consider putting that special
/// logic in the data type or feature's [Repository] instead.
///
/// The [RequestType] parameter on [RequestDetails] can be used to
/// control which sources are asked, which is helpful when you want to force a
/// cache read or cache miss.
///
/// To retry failed operations, supply a [RetryPolicy], or use the default value
/// which aims to provide reasonable defaults.
///
/// See also:
///   * [RetryPolicy] which controls how failed operations are retried.
/// {@endtemplate}
class SourceList<T> extends DataContract<T>
    with MessageWriteMixin<T>, ReadinessMixin<void> {
  /// {@macro SourceList}
  SourceList({
    required this.sources,
    required this.bindings,
    this.connectivityService,
    this.retryPolicy,
    this.allowExpiredByDefault = false,
    DateTime Function()? getTime,
  }) : _getTime = getTime {
    assert(
      sources.whereType<WatchableSource<T>>().length <= 1,
      'A SourceList may contain at most 1 WatchableSource.',
    );
    for (final source in sources) {
      if (!source.hasBindings) {
        source.bindings = bindings;
      }
    }
    if (retryPolicy != null) {
      _retrySub = retryPolicy!.onRetryOperation().listen(_retryOperation);
    }
    if (connectivityService != null && retryPolicy != null) {
      _connectivitySub = connectivityService!.listen((status) {
        if (status) {
          unawaited(retryPolicy!.onReconnected().then(_onReconnected));
        }
      });
    }
    assert(() {
      validate();
      return true;
    }(), 'SourceList has invalid definition.');
  }

  /// Testing-friendly constructor for wiring things up that don't actually
  /// require a functioning [SourceList].
  factory SourceList.empty(Bindings<T> bindings) =>
      SourceList(sources: [], bindings: bindings);

  final _activeWatchStreams = <String, Stream<ReadResult<T>>>{};
  final _activeWatchListStreams = <String, Stream<ReadListResult<T>>>{};
  final _activeWatchByIdsStreams = <String, Stream<ReadListResult<T>>>{};

  StreamSubscription<Operation<T>>? _retrySub;
  StreamSubscription<bool>? _connectivitySub;

  /// {@macro Bindings}
  final Bindings<T> bindings;

  /// Iterable of data [Source] objects which this [SourceList] will use to load
  /// requested data.
  final List<Source<T>> sources;

  /// Connectivity service for this [SourceList]. If this is supplied, then
  /// operations which fail due to a device being offline are immediately
  /// routed to the [RetryPolicy] class for triage.
  ///
  /// Because pkg:data_layer is a pure Dart package, capable of being used on
  /// the server for loading data from other servers, this is a concept which
  /// only truly applies to clients. As such, an implementation for
  /// [ConnectivityService], which uses pkg:connectivity_plus, is provided
  /// in pkg:data_layer_connectivity.
  final ConnectivityService? connectivityService;

  /// Retry policy for this [SourceList]. If this is supplied, then operations
  /// which fail due to connectivity or server issues can be retried.
  final RetryPolicy<T>? retryPolicy;

  /// Default policy for whether expired local cache entries may be returned as
  /// a fallback when remote sources fail or the device is offline.
  ///
  /// Individual operations can override this via [RequestDetails.allowExpired].
  final bool allowExpiredByDefault;

  bool _shouldAllowExpired(RequestDetails details) =>
      details.allowExpired ?? allowExpiredByDefault;

  /// Prepares an [Operation] for the first pass (the normal "fresh local, then
  /// remote" pass).
  ///
  /// When a caller sets `RequestDetails.allowExpired = true`, they are asking
  /// for expired local data *only as a fallback* if remote sources fail or the
  /// device is offline — not to skip fresh remote fetches when online. Because
  /// [LocalSource] honors `operation.details.allowExpired` directly, passing
  /// `allowExpired: true` into a [LocalSource] during the first pass would
  /// cause it to return stale cached items immediately and never hit the remote
  /// source.
  ///
  /// This helper strips `allowExpired` to `false` for [LocalSource]s during the
  /// first pass so only fresh items satisfy it, reserving expired cache reads
  /// for the second-pass fallback methods.
  Operation<T> _firstPassOperation<O extends Operation<T>>(
    Source<T> source,
    O operation,
  ) {
    if (source is LocalSource<T> && operation.details.allowExpired == true) {
      return operation.copyWith(
        details: RequestDetails(
          allowExpired: false,
          filter: operation.details.filter,
          forceInsert: operation.details.forceInsert,
          requestType: operation.details.requestType,
          pagination: operation.details.pagination,
          shouldRetry: operation.details.shouldRetry,
          ttl: operation.details.ttl,
        ),
      );
    }
    return operation;
  }

  final Logger _log = Logger('SourceList<$T>');

  DateTime Function()? _getTime;

  /// {@macro Repository.getTime}
  DateTime Function() get getTime {
    if (_getTime == null) {
      throw StateError(
        'getTime not initialized in $this. Repositories set this on their '
        'SourceList directly, but if you are creating this SourceList on your '
        'own then you must pass or set the variable yourself.',
      );
    }
    return _getTime!;
  }

  set getTime(DateTime Function() value) => _getTime = value;

  /// Returns all sources that match a given [RequestType]. Unmatches sources
  /// are also returned with that indicator, so they can still be stored in a
  /// list of empty sources for the purposes of caching.
  Iterable<MatchedSource<T>> getSources({
    RequestType requestType = RequestType.global,
    bool reversed = false,
  }) sync* {
    final orderedSources = reversed ? sources.reversed : sources;
    for (final source in orderedSources) {
      if (requestType.includes(source.sourceType)) {
        yield MatchedSource.matched(source);
      }
      yield MatchedSource.unmatched(source);
    }
  }

  Future<void> _cacheItem(
    List<Source<T>> emptySources,
    WriteOperation<T> operation,
  ) async {
    for (final source in emptySources) {
      if (source.supports(operation.type)) {
        await source.setItem(operation);
      }
    }
  }

  Future<void> _cacheItems(
    List<Source<T>> emptySources,
    WriteListOperation<T> operation,
  ) async {
    for (final source in emptySources) {
      if (source.supports(operation.type)) {
        await source.setItems(operation);
      }
    }
  }

  /// Checks connectivity if a [ConnectivityService] is provided. If the device
  /// is offline, throws a [NoConnectivityException].
  ///
  /// A no-op if no [ConnectivityService] is provided.
  Future<void> checkConnectivity(RequestDetails details) async {
    if (details.isLocal) {
      // Local requests don't need connectivity.
      return;
    }
    if (connectivityService != null) {
      if (!await connectivityService!.isConnected) {
        throw NoConnectivityException();
      }
    }
  }

  WatchableSource<T> _getWatchableSource(RequestDetails details) {
    final matchedSources = getSources(
      requestType: details.requestType,
      reversed: true,
    ).where((s) => s.matched).map((s) => s.source);

    for (final source in matchedSources) {
      if (source is WatchableSource<T> &&
          source.supports(SourceOperationType.watch)) {
        return source;
      }
    }

    throw StateError(
      'Cannot call watch methods on a SourceList when none of its sources are '
      'a valid WatchableSource.',
    );
  }

  List<LocalSource<T>> _localSourcesToCacheTo([Source<T>? originSource]) {
    return getSources(requestType: .local)
        .where(
          (s) =>
              s.matched &&
              s.source is LocalSource<T> &&
              s.source != originSource,
        )
        .map((s) => s.source as LocalSource<T>)
        .toList();
  }

  /// Opens a live stream which will yield the current matching model
  /// periodically via a [ReadResult].
  Stream<ReadResult<T>> watch(WatchOperation<T> operation) {
    if (_activeWatchStreams.containsKey(operation.cacheKey)) {
      return _activeWatchStreams[operation.cacheKey]!;
    }

    final watchableSource = _getWatchableSource(operation.details);
    final localSources = _localSourcesToCacheTo(watchableSource);

    StreamSubscription<ReadResult<T>>? sub;
    late final StreamController<ReadResult<T>> controller;

    controller = StreamController<ReadResult<T>>.broadcast(
      onListen: () {
        sub = watchableSource.watch(operation).listen(
          (result) async {
            if (result is ReadSuccess<T> && result.item != null) {
              final writeOp = WriteOperation<T>(
                operationId: operation.operationId,
                details: operation.details,
                item: result.item as T,
                createdAt: getTime(),
              );
              await _cacheItem(localSources, writeOp);
            }
            controller.add(result);
          },
          onError: controller.addError,
        );
      },
      onCancel: () {
        sub?.cancel().ignore();
        _activeWatchStreams.remove(operation.cacheKey);
      },
    );

    final stream = controller.stream;
    _activeWatchStreams[operation.cacheKey] = stream;
    return stream;
  }

  /// Opens a live stream which will yield the current matching models
  /// periodically via a [ReadListResult].
  Stream<ReadListResult<T>> watchList(WatchListOperation<T> operation) {
    if (_activeWatchListStreams.containsKey(operation.cacheKey)) {
      return _activeWatchListStreams[operation.cacheKey]!;
    }

    final watchableSource = _getWatchableSource(operation.details);
    final localSources = _localSourcesToCacheTo(watchableSource);

    StreamSubscription<ReadListResult<T>>? sub;
    late final StreamController<ReadListResult<T>> controller;

    controller = StreamController<ReadListResult<T>>.broadcast(
      onListen: () {
        sub = watchableSource.watchList(operation).listen(
          (result) async {
            if (result is ReadListSuccess<T>) {
              final writeOp = WriteListOperation<T>(
                operationId: operation.operationId,
                details: operation.details,
                items: result.items,
                createdAt: getTime(),
              );
              if (result.items.isNotEmpty) {
                await _cacheItems(localSources, writeOp);
              } else {
                await clearForRequest(operation.details);
              }
            }
            controller.add(result);
          },
          onError: controller.addError,
        );
      },
      onCancel: () {
        sub?.cancel().ignore();
        _activeWatchListStreams.remove(operation.cacheKey);
      },
    );

    final stream = controller.stream;
    _activeWatchListStreams[operation.cacheKey] = stream;
    return stream;
  }

  /// Opens a live stream which will yield the current matching models
  /// periodically via a [ReadListResult].
  Stream<ReadListResult<T>> watchByIds(WatchByIdsOperation<T> operation) {
    if (_activeWatchByIdsStreams.containsKey(operation.cacheKey)) {
      return _activeWatchByIdsStreams[operation.cacheKey]!;
    }

    final watchableSource = _getWatchableSource(operation.details);
    final localSources = _localSourcesToCacheTo(watchableSource);

    StreamSubscription<ReadListResult<T>>? sub;
    late final StreamController<ReadListResult<T>> controller;

    controller = StreamController<ReadListResult<T>>.broadcast(
      onListen: () {
        sub = watchableSource.watchByIds(operation).listen(
          (result) async {
            if (result is ReadListSuccess<T>) {
              for (final localSource in localSources) {
                for (final item in result.items) {
                  await localSource.setItem(
                    WriteOperation<T>(
                      operationId: operation.operationId,
                      item: item,
                      details: operation.details,
                      createdAt: getTime(),
                    ),
                  );
                }
                if (!operation.details.isLocal &&
                    result.missingItemIds.isNotEmpty) {
                  await localSource.deleteIds(result.missingItemIds.toSet());
                }
              }
            }
            controller.add(result);
          },
          onError: controller.addError,
        );
      },
      onCancel: () {
        sub?.cancel().ignore();
        _activeWatchByIdsStreams.remove(operation.cacheKey);
      },
    );

    final stream = controller.stream;
    _activeWatchByIdsStreams[operation.cacheKey] = stream;
    return stream;
  }

  /// Invokes a callback function with retry logic.
  Future<R> _guarded<R>(
    Operation<T> operation,
    Future<R> Function() fn,
    R Function() connectivityFailureBuilder,
  ) async {
    assert(
      () {
        operation.validate();
        return true;
      }(),
      '$operation has invalid configuration',
    );
    if (retryPolicy == null) {
      return fn();
    }
    try {
      await checkConnectivity(operation.details);
    } on NoConnectivityException {
      if (operation.isRead && _shouldAllowExpired(operation.details)) {
        _log.fine(
          'Device is offline, attempting expired local cache fallback for '
          '$operation',
        );
      } else {
        if (retryPolicy!.shouldRetry(operation, .connectivity)) {
          _log.fine('Device is offline, storing $operation for retry');
          await retryPolicy!.storeOperationForRetry(operation, .connectivity);
        }
        return connectivityFailureBuilder();
      }
    }
    final result = await fn();
    bool shouldRetry = false;
    FailureReason? failureReason;

    switch (result) {
      case ReadFailure<T>(:final reason) ||
          ReadListFailure<T>(:final reason) ||
          WriteFailure<T?>(:final reason) ||
          WriteListFailure<T>(:final reason) ||
          DeleteFailure<T>(:final reason):
        shouldRetry = retryPolicy!.shouldRetry(operation, reason);
        failureReason = reason;
      //
      case ReadSuccess<T>() ||
          ReadListSuccess<T>() ||
          WriteSuccess<T?>() ||
          WriteListSuccess<T>() ||
          DeleteSuccess<T>():
        // Capture these just to route unhandled results to the catch-all.
        break;

      case _:
        _log.warning('Unhandled result: $result');
    }

    if (shouldRetry) {
      _log.fine(
        'Operation error: $failureReason, storing $operation for retry',
      );
      await retryPolicy!.storeOperationForRetry(operation, failureReason!);
    }
    return result;
  }

  @override
  Future<ReadResult<T>> getById(ReadOperation<T> operation) async {
    return _guarded<ReadResult<T>>(
      operation,
      () => _getById(operation),
      () => ReadFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<ReadResult<T>> _getById(ReadOperation<T> operation) async {
    operation.details.assertEmpty('SourceList<$T>.getById');

    final emptySources = <Source<T>>[];
    final sourcesIter = getSources(
      requestType: operation.details.requestType,
    );
    for (final ms in sourcesIter) {
      if (ms.unmatched || !ms.source.supports(operation.type)) {
        if (ms.unmatched) {
          emptySources.add(ms.source);
        }
        continue;
      }
      final source = ms.source;
      if (source.sourceType == SourceType.remote &&
          connectivityService != null &&
          !await connectivityService!.isConnected) {
        return _getByIdExpiredFallback(
          operation,
          ReadFailure<T>(.connectivity, 'The device is offline.'),
        );
      }
      final sourceResult = await source.getById(
        _firstPassOperation(source, operation) as ReadOperation<T>,
      );

      switch (sourceResult) {
        case ReadSuccess(:final item):
          if (item != null) {
            await _cacheItem(
              emptySources,
              WriteOperation<T>(
                operationId: operation.operationId,
                details: operation.details,
                item: item,
                createdAt: operation.createdAt,
                attemptNumber: operation.attemptNumber,
              ),
            );
            return sourceResult;
          }
          emptySources.add(source);
        case ReadFailure<T>():
          return _getByIdExpiredFallback(operation, sourceResult);
      }
    }
    // Non-local requests that hit a remote failure or offline state already
    // returned via `_getByIdExpiredFallback` above; reaching here on a
    // non-local request means the server authoritatively returned null, so we
    // must not resurrect stale local data. Local-only requests never queried a
    // remote source, so fall back to expired local data here if permitted.
    if (operation.details.isLocal && _shouldAllowExpired(operation.details)) {
      return _getByIdExpiredFallback(
        operation,
        ReadSuccess<T>(null, details: operation.details),
      );
    }
    return ReadSuccess<T>(null, details: operation.details);
  }

  Future<ReadResult<T>> _getByIdExpiredFallback(
    ReadOperation<T> operation,
    ReadResult<T> onMiss,
  ) async {
    // Respect the effective policy (per-request override or SourceList
    // default); if expired fallback is disabled, surface the original result.
    if (!_shouldAllowExpired(operation.details)) {
      return onMiss;
    }

    // Build a local-only copy with `allowExpired: true` so LocalSource skips
    // its TTL freshness check while keeping the rest of the request intact.
    final fallbackOp = operation.copyWith(
      details: operation.details.localCopy(allowExpired: true),
    );

    // Query all LocalSources directly (ignoring RequestType.refresh, which
    // skipped local sources on the first pass) in priority order until one
    // yields an expired item.
    for (final source in sources.whereType<LocalSource<T>>()) {
      if (!source.supports(fallbackOp.type)) continue;
      final result = await source.getById(fallbackOp);
      if (result is ReadSuccess<T> && result.item != null) {
        // Restore the caller's original RequestDetails and flag `isStale: true`
        // so the UI knows this came from expired fallback storage.
        return ReadSuccess<T>(
          result.item,
          details: operation.details,
          isStale: true,
        );
      }
    }

    // No expired copy existed either; return the original failure or empty
    // local miss result.
    return onMiss;
  }

  @override
  Future<ReadListResult<T>> getByIds(ReadByIdsOperation<T> operation) async {
    return _guarded<ReadListResult<T>>(
      operation,
      () => _getByIds(operation),
      () => ReadListFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<ReadListResult<T>> _getByIds(ReadByIdsOperation<T> operation) async {
    operation.details.assertEmpty('SourceList<$T>.getByIds');

    final items = <String, T>{};
    final pastSources = <Source<T>>[];
    final backfillMap = <Source<T>, Set<T>>{};

    // Copy the list of ids.
    // Called `missingIds` not because we've deemed these are all missing, but
    // because we're going to iteratively remove items that are locally known -
    // meaning at the end of the loop, remaining ids will be confirmed missing.
    var missingIds = Set<String>.from(operation.itemIds);

    for (final ms in getSources(requestType: operation.details.requestType)) {
      if (missingIds.isEmpty) {
        break;
      }

      if (ms.unmatched || !ms.source.supports(operation.type)) {
        pastSources.add(ms.source);
        continue;
      }
      if (ms.source.sourceType == SourceType.remote &&
          connectivityService != null &&
          !await connectivityService!.isConnected) {
        return _getByIdsExpiredFallback(
          operation,
          items,
          missingIds,
          ReadListFailure<T>(.connectivity, 'The device is offline.'),
        );
      }
      final sourceResult = await ms.source.getByIds(
        _firstPassOperation(ms.source, operation.copyWith(itemIds: missingIds))
            as ReadByIdsOperation<T>,
      );

      switch (sourceResult) {
        case ReadListFailure<T>():
          return _getByIdsExpiredFallback(
            operation,
            items,
            missingIds,
            sourceResult,
          );
        case ReadListSuccess<T>():
          items.addAll(sourceResult.itemsMap);
          // Mark which sources needs which items
          for (final pastSource in pastSources) {
            backfillMap.putIfAbsent(pastSource, () => <T>{});
            backfillMap[pastSource]!.addAll(sourceResult.items);
          }

          // Remove any now-known Ids from `missingIds`
          missingIds = missingIds.where((id) => !items.containsKey(id)).toSet();

          // Note that we've already processed this Source, so if future
          // Sources produce any new items, we can backfill them to here.
          pastSources.add(ms.source);
      }
    }

    // Persist any items we found to local stores
    for (final pastSource in backfillMap.keys) {
      if (pastSource is! LocalSource<T>) continue;

      if (backfillMap[pastSource]!.isNotEmpty) {
        for (final item in backfillMap[pastSource]!) {
          // await pastSource.setItem(item, details);
          await pastSource.setItem(
            WriteOperation<T>(
              operationId: operation.operationId,
              item: item,
              details: operation.details,
              createdAt: getTime(),
            ),
          );
        }
      }

      if (!operation.details.isLocal && missingIds.isNotEmpty) {
        // Missing Ids at this point would mean that we tried to load data from
        // the server and still failed to pull in certain Ids. That means they
        // don't exist anymore, and thus we can delete them from any local
        // caches.
        await pastSource.deleteIds(missingIds);
      }
    }

    // Non-local requests already pursued `_getByIdsExpiredFallback` on remote
    // failure/offline; reaching here on a non-local request means the server
    // authoritatively confirmed `missingIds` do not exist. Local-only requests
    // never queried a remote source, so fall back to expired local copies here.
    if (operation.details.isLocal &&
        missingIds.isNotEmpty &&
        _shouldAllowExpired(operation.details)) {
      return _getByIdsExpiredFallback(
        operation,
        items,
        missingIds,
        ReadListResult<T>.fromMap(items, operation.details, missingIds),
      );
    }

    return ReadListResult<T>.fromMap(items, operation.details, missingIds);
  }

  Future<ReadListResult<T>> _getByIdsExpiredFallback(
    ReadByIdsOperation<T> operation,
    Map<String, T> freshItems,
    Set<String> missingIds,
    ReadListResult<T> onMiss,
  ) async {
    if (!_shouldAllowExpired(operation.details)) {
      return onMiss;
    }
    final mergedItems = Map<String, T>.from(freshItems);
    var remainingMissing = Set<String>.from(missingIds);
    var recoveredAny = false;

    for (final source in sources.whereType<LocalSource<T>>()) {
      if (remainingMissing.isEmpty) break;
      if (!source.supports(operation.type)) continue;

      final result = await source.getByIds(
        operation.copyWith(
          itemIds: remainingMissing,
          details: operation.details.localCopy(allowExpired: true),
        ),
      );
      if (result is ReadListSuccess<T> && result.itemsMap.isNotEmpty) {
        recoveredAny = true;
        mergedItems.addAll(result.itemsMap);
        remainingMissing = remainingMissing
            .where((id) => !mergedItems.containsKey(id))
            .toSet();
      }
    }

    if (!recoveredAny) {
      return onMiss;
    }
    return ReadListResult<T>.fromMap(
      mergedItems,
      operation.details,
      remainingMissing,
      isStale: true,
    );
  }

  @override
  Future<ReadListResult<T>> getItems(ReadListOperation<T> operation) async {
    return _guarded<ReadListResult<T>>(
      operation,
      () => _getItems(operation),
      () => ReadListFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<ReadListResult<T>> _getItems(ReadListOperation<T> operation) async {
    final emptySources = <Source<T>>[];
    for (final ms in getSources(requestType: operation.details.requestType)) {
      if (ms.unmatched || !ms.source.supports(operation.type)) {
        emptySources.add(ms.source);
        continue;
      }

      if (ms.source.sourceType == SourceType.remote &&
          connectivityService != null &&
          !await connectivityService!.isConnected) {
        return _getItemsExpiredFallback(
          operation,
          ReadListFailure<T>(.connectivity, 'The device is offline.'),
        );
      }

      final sourceResult = await ms.source.getItems(
        _firstPassOperation(ms.source, operation) as ReadListOperation<T>,
      );

      switch (sourceResult) {
        case ReadListSuccess<T>():
          final items = sourceResult.items;
          if (items.isNotEmpty) {
            await _cacheItems(
              emptySources,
              WriteListOperation<T>(
                operationId: operation.operationId,
                items: items,
                details: operation.details,
                createdAt: getTime(),
              ),
            );
            return ReadListResult<T>.fromList(
              items,
              operation.details,
              {},
              bindings.getId,
            );
          } else {
            emptySources.add(ms.source);
          }
        case ReadListFailure<T>():
          return _getItemsExpiredFallback(operation, sourceResult);
      }
    }

    // Lastly, help any local sources track their known empty sets.
    if (operation.details.requestType == RequestType.global ||
        operation.details.requestType == RequestType.refresh) {
      for (final source in emptySources) {
        if (source is LocalSource<T>) {
          await source.setItems(
            WriteListOperation<T>(
              operationId: operation.operationId,
              items: <T>[],
              details: operation.details,
              createdAt: getTime(),
            ),
          );
        }
      }
    }
    // Non-local requests already pursued `_getItemsExpiredFallback` on remote
    // failure/offline; reaching here on a non-local request means the server
    // authoritatively returned an empty list, so we must not resurrect stale
    // local data. Local-only requests never queried a remote source, so fall
    // back to expired local data here if permitted.
    if (operation.details.isLocal && _shouldAllowExpired(operation.details)) {
      return _getItemsExpiredFallback(
        operation,
        ReadListResult<T>.fromList([], operation.details, {}, bindings.getId),
      );
    }
    return ReadListResult<T>.fromList(
      [],
      operation.details,
      {},
      bindings.getId,
    );
  }

  Future<ReadListResult<T>> _getItemsExpiredFallback(
    ReadListOperation<T> operation,
    ReadListResult<T> onMiss,
  ) async {
    if (!_shouldAllowExpired(operation.details)) {
      return onMiss;
    }
    final fallbackDetails =
        operation.details.requestType == RequestType.allLocal
        ? RequestDetails(
            allowExpired: true,
            filter: operation.details.filter,
            forceInsert: operation.details.forceInsert,
            requestType: RequestType.allLocal,
            pagination: operation.details.pagination,
            shouldRetry: operation.details.shouldRetry,
            ttl: operation.details.ttl,
          )
        : operation.details.localCopy(allowExpired: true);
    final fallbackOp = operation.copyWith(details: fallbackDetails);
    for (final source in sources.whereType<LocalSource<T>>()) {
      if (!source.supports(fallbackOp.type)) continue;
      final result = await source.getItems(fallbackOp);
      if (result is ReadListSuccess<T> && result.items.isNotEmpty) {
        return ReadListResult<T>.fromList(
          result.items,
          operation.details,
          {},
          bindings.getId,
          isStale: true,
        );
      }
    }
    return onMiss;
  }

  @override
  Future<WriteResult<T>> setItem(WriteOperation<T> operation) async {
    operation.details.assertNoFilter('SourceList<$T>.setItem');
    return _guarded<WriteResult<T>>(
      operation,
      () => _setItem(operation),
      () => WriteFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<WriteResult<T>> _setItem(WriteOperation<T> operation) async {
    T itemCopy = operation.item;
    for (final ms in getSources(
      requestType: operation.details.requestType,
      // Hit API first if item is new, so as to get an Id
      reversed: bindings.getId(operation.item) == null,
    )) {
      if (ms.unmatched || !ms.source.supports(operation.type)) continue;

      final result = await ms.source.setItem(
        operation.copyWith(item: itemCopy),
      );

      switch (result) {
        case WriteSuccess<T>():
          if (bindings.getId(operation.item) == null) {
            if (bindings.getId(result.item) == null) {
              return WriteFailure<T>(
                FailureReason.serverError,
                'Failed to generate Id for new $T',
              );
            }
            itemCopy = result.item;
          }
        case WriteFailure<T>():
          return result;
      }
    }
    return WriteSuccess<T>(itemCopy, details: operation.details);
  }

  @override
  Future<WriteResult<T?>> sendMessage(
    SendMessageOperation<T> operation,
  ) async {
    operation.details.assertNoFilter('SourceList<$T>.sendMessage');
    return _guarded<WriteResult<T?>>(
      operation,
      () => _sendMessage(operation),
      () => WriteFailure<T?>(.connectivity, 'The device is offline.'),
    );
  }

  Future<WriteResult<T?>> _sendMessage(
    SendMessageOperation<T> operation,
  ) async {
    WriteResult<T?>? finalResult;

    final emptySources = getSources(requestType: operation.details.requestType)
        .where((ms) => !ms.unmatched && ms.source is LocalSource)
        .map((ms) => ms.source)
        .toList();

    for (final ms in getSources(
      requestType: operation.details.requestType,
      reversed: operation.targetId == null, // Hit API first if target is new
    )) {
      if (ms.unmatched || ms.source is LocalSource) continue;

      if (ms.source case final MessageWriteMixin<T> messageSource) {
        if (messageSource.supports(operation.type)) {
          final result = await messageSource.sendMessage(operation);
          if (ms.source.sourceType == SourceType.remote) {
            finalResult = result;
          }
        }
      } else {
        _log.finest(
          'Source ${ms.source} does not support sendMessage. '
          'Continuing on to next source.',
        );
      }
    }

    if (finalResult is WriteSuccess<T?>) {
      if (finalResult.item case final item?) {
        if (bindings.getId(item) != null) {
          await _cacheItem(
            emptySources,
            WriteOperation<T>(
              operationId: operation.operationId,
              details: operation.details,
              item: item,
              createdAt: operation.createdAt,
            ),
          );
        }
      }
    }

    return finalResult ??
        WriteFailure<T?>(
          FailureReason.serverError,
          'No source successfully sent the message.',
        );
  }

  @override
  Future<WriteListResult<T>> setItems(WriteListOperation<T> operation) async {
    return _guarded<WriteListResult<T>>(
      operation,
      () => _setItems(operation),
      () => WriteListFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<WriteListResult<T>> _setItems(WriteListOperation<T> operation) async {
    for (final ms in getSources(requestType: operation.details.requestType)) {
      if (ms.unmatched || !ms.source.supports(operation.type)) continue;
      final result = await ms.source.setItems(operation);
      if (result is WriteListFailure) {
        return result;
      }
    }
    return WriteListSuccess<T>(operation.items, details: operation.details);
  }

  @override
  Future<DeleteResult<T>> deleteItem(DeleteOperation<T> operation) async {
    operation.details.assertNoFilter('SourceList<$T>.deleteItem');
    return _guarded<DeleteResult<T>>(
      operation,
      () => _deleteItem(operation),
      () => DeleteFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<DeleteResult<T>> _deleteItem(DeleteOperation<T> operation) async {
    for (final ms in getSources(requestType: operation.details.requestType)) {
      if (ms.unmatched || !ms.source.supports(operation.type)) continue;
      final result = await ms.source.deleteItem(operation);
      if (result is DeleteFailure<T>) {
        return result;
      }
    }
    return DeleteSuccess<T>(operation.details);
  }

  @override
  Future<DeleteResult<T>> deleteItems(DeleteListOperation<T> operation) async {
    return _guarded<DeleteResult<T>>(
      operation,
      () => _deleteItems(operation),
      () => DeleteFailure<T>(.connectivity, 'The device is offline.'),
    );
  }

  Future<DeleteResult<T>> _deleteItems(DeleteListOperation<T> operation) async {
    for (final ms in getSources(requestType: operation.details.requestType)) {
      if (ms.unmatched || !ms.source.supports(operation.type)) continue;
      final result = await ms.source.deleteItems(operation);
      if (result is DeleteFailure<T>) {
        return result;
      }
    }
    return DeleteSuccess<T>(operation.details);
  }

  @override
  FutureOr<void> performInitialization() async {
    final futures = <Future<dynamic>>[];
    for (final source in sources) {
      if (source is ReadinessMixin) {
        futures.add((source as ReadinessMixin).ready);
      }
    }
    if (retryPolicy != null) {
      futures.add(retryPolicy!.ready);
    }
    await Future.wait(futures);
    markReady(null);
  }

  /// Calls clear on all [LocalSource]s.
  Future<void> clear() async {
    for (final s in sources) {
      if (s is LocalSource) {
        await (s as LocalSource<T>).clear();
      }
    }
  }

  /// Clears all local data cached against this request.
  Future<void> clearForRequest(RequestDetails details) async {
    for (final source in sources) {
      if (source is! LocalSource) continue;
      await (source as LocalSource<T>).clearForRequest(details);
    }
  }

  Future<void> _onReconnected(List<Operation<T>> operations) async {
    _log.fine('Reconnected, retrying ${operations.length} operations');
    final sorted = [...operations]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final operation in sorted) {
      await _retryOperation(operation);
    }
  }

  Future<void> _retryOperation(Operation<T> operation) async {
    final Object? result;
    switch (operation) {
      case ReadOperation<T>():
        result = await getById(operation);
      case ReadListOperation<T>():
        result = await getItems(operation);
      case ReadByIdsOperation<T>():
        result = await getByIds(operation);
      case WriteOperation<T>():
        result = await setItem(operation);
      case WriteListOperation<T>():
        result = await setItems(operation);
      case DeleteOperation<T>():
        result = await deleteItem(operation);
      case DeleteListOperation<T>():
        result = await deleteItems(operation);
      case SendMessageOperation<T>():
        result = await sendMessage(operation);
      case WatchOperation<T>():
        watch(operation);
        result = null;
      case WatchListOperation<T>():
        watchList(operation);
        result = null;
      case WatchByIdsOperation<T>():
        watchByIds(operation);
        result = null;
    }

    if (retryPolicy == null) return;

    final bool shouldClearFromPersistence = switch (result) {
      ReadSuccess<T>() ||
      ReadListSuccess<T>() ||
      WriteSuccess<T?>() ||
      WriteListSuccess<T>() ||
      DeleteSuccess<T>() => true,
      ReadFailure<T>(:final reason) ||
      ReadListFailure<T>(:final reason) ||
      WriteFailure<T?>(:final reason) ||
      WriteListFailure<T>(:final reason) ||
      DeleteFailure<T>(:final reason) =>
        !retryPolicy!.shouldRetry(operation, reason),
      _ => false,
    };

    if (shouldClearFromPersistence) {
      await retryPolicy!.markComplete(operation);
    }
  }

  /// Closes the [SourceList] and releases any resources it holds, including
  /// its [retryPolicy] if one was provided.
  Future<void> close() async {
    await Future.wait([
      _connectivitySub?.cancel() ?? Future<void>.value(),
      _retrySub?.cancel() ?? Future<void>.value(),
      retryPolicy?.close() ?? Future<void>.value(),
    ]);
  }

  /// Checks for invalid configurations.
  void validate() {
    bool hasSeenRemoteSource = false;
    for (final source in sources) {
      if (source.sourceType == .remote) {
        hasSeenRemoteSource = true;
      }
      if (hasSeenRemoteSource && source.sourceType == .local) {
        throw AssertionError(
          'Local Source found after Remote Source in $this. Local Sources must '
          'precede Remote Sources.',
        );
      }
    }
  }

  @override
  String toString() => 'SourceList<$T>(sources: $sources)';
}

/// Indicates whether a given [Source] was queried within a request, which is
/// used when during the write-through cache phase.
class MatchedSource<T> {
  MatchedSource._({required this.source, required this.matched});

  /// Flavor of [Source] that matched the given [RequestType]. This [Source]
  /// will be asked for the desired data.
  factory MatchedSource.matched(Source<T> source) =>
      MatchedSource._(source: source, matched: true);

  /// Flavor of [Source] that did not match the given [RequestType]. This
  /// [Source] will not be asked for the desired data and will only be able to
  /// cache the results of another [Source], if appropriate.
  factory MatchedSource.unmatched(Source<T> source) =>
      MatchedSource._(source: source, matched: false);

  /// {@macro Source}
  final Source<T> source;

  /// Whether or not this [Source] matched the given [RequestType].
  final bool matched;

  /// Opposite of [matched].
  bool get unmatched => !matched;

  @override
  String toString() => 'MatchedSource(matched=$matched, source=$source)';
}
