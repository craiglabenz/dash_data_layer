import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:logging/logging.dart';
import 'package:meta/meta.dart';
import 'package:uuid/uuid.dart';

/// {@template repo}
/// Data abstraction most likely to be exposed to other layers of the
/// application. Subclasses of this are where domain-specific logic should live.
/// {@endtemplate}
class Repository<T> with ReadinessMixin<void> {
  /// {@macro repo}
  Repository(
    this.sourceList, {
    String? loggerName,
    DateTime Function()? getTime,
  }) : getTime = getTime ?? _defaultGetTime,
       _log = Logger(loggerName ?? 'Repository<$T>') {
    sourceList.getTime = this.getTime;
  }

  /// Data loader within a [Repository] which can cascade through a list of data
  /// sources, treating each as a write-through cache.
  final SourceList<T> sourceList;

  late final Logger _log;

  /// Generates a unique operation ID, which defaults to v7 to preserve
  /// chronological ordering for logging and debugging purposes.
  String generateOperationId() => const Uuid().v7();

  /// Fallback for getting the current time, which defaults to the current
  /// time in UTC. Override this by passing `getTime` to the constructor to
  /// control the clock in tests.
  static DateTime _defaultGetTime() => DateTime.now().toUtc();

  /// {@template Repository.getTime}
  /// Reads the wall clock to annotate operations.
  /// {@endtemplate}
  final DateTime Function() getTime;

  void _assertNotDroppingStale(
    RequestDetails? details,
    String methodName,
    String allowExpiredAlternative,
  ) {
    assert(
      !(details?.allowExpired ?? sourceList.allowExpiredByDefault),
      '$methodName() discards `isStale`, but allowExpired is enabled '
      '(RequestDetails.allowExpired=${details?.allowExpired}, '
      'SourceList.allowExpiredByDefault=${sourceList.allowExpiredByDefault}). '
      'Call $allowExpiredAlternative() instead to receive `isStale`, or '
      'explicitly pass RequestDetails(allowExpired: false).',
    );
  }

  Future<(T? item, bool isStale)> _getById(
    String id, {
    RequestDetails? details,
  }) async {
    await ready;
    final result = await sourceList.getById(
      ReadOperation<T>(
        operationId: generateOperationId(),
        itemId: id,
        details: details ?? RequestDetails.read(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case ReadSuccess<T>():
        return (result.itemOrRaise(), result.isStale);
      case ReadFailure<T>():
        _log.info('Failed to read $T with Id $id :: $result.error');
        return (null, false);
    }
  }

  /// {@template Repository.getById}
  /// Loads an item by the given [id] if it exists.
  /// {@endtemplate}
  Future<T?> getById(String id, {RequestDetails? details}) async {
    _assertNotDroppingStale(details, 'getById', 'getByIdAllowExpired');
    return (await _getById(id, details: details)).$1;
  }

  /// Loads an item by the given [id], falling back to expired cached data if
  /// fresh data is unavailable.
  ///
  /// Returns `(item, isStale)` where `isStale` is `true` if `item` was served
  /// from an expired cache entry.
  Future<(T? item, bool isStale)> getByIdAllowExpired(
    String id, {
    RequestDetails? details,
  }) => _getById(
    id,
    details: (details ?? RequestDetails.read()).copyWith(allowExpired: true),
  );

  /// {@template Repository.watch}
  /// Opens a live stream for the item with the given [id].
  /// {@endtemplate}
  Stream<T?> watch(String id, {RequestDetails? details}) async* {
    await ready;
    yield* sourceList
        .watch(
          WatchOperation<T>(
            operationId: generateOperationId(),
            itemId: id,
            details: details ?? RequestDetails.read(),
            createdAt: getTime(),
          ),
        )
        .map((result) {
          switch (result) {
            case ReadSuccess<T>():
              return result.itemOrRaise();
            case ReadFailure<T>():
              _log.info('Failed to read $T with Id $id :: $result.error');
              return null;
          }
        });
  }

  Future<(List<T> items, Set<String> missingIds, bool isStale)> _getByIds(
    Set<String> ids, {
    RequestDetails? details,
  }) async {
    await ready;
    final result = await sourceList.getByIds(
      ReadByIdsOperation<T>(
        operationId: generateOperationId(),
        itemIds: ids,
        details: details ?? RequestDetails.read(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case ReadListSuccess<T>():
        final success = result.getOrRaise();
        return (
          success.items.toList(),
          success.missingItemIds,
          success.isStale,
        );
      case ReadListFailure<T>():
        _log.info(
          'Failed to load $T with Ids $ids :: ${result.errorOrRaise()}',
        );
        return (<T>[], ids, false);
    }
  }

  /// {@template Repository.getByIds}
  /// Loads all items in the given Id set. If any Ids were not fulfilled, they
  /// are included in `missingIds`.
  /// {@endtemplate}
  Future<(List<T> items, Set<String> missingIds)> getByIds(
    Set<String> ids, {
    RequestDetails? details,
  }) async {
    _assertNotDroppingStale(details, 'getByIds', 'getByIdsAllowExpired');
    final (items, missingIds, _) = await _getByIds(ids, details: details);
    return (items, missingIds);
  }

  /// Loads all items in the given Id set, falling back to expired cached data
  /// for any Ids unavailable from fresh sources.
  ///
  /// Returns `(items, missingIds, isStale)` where `isStale` is `true` if any
  /// returned items came from expired cache entries.
  Future<(List<T> items, Set<String> missingIds, bool isStale)>
  getByIdsAllowExpired(
    Set<String> ids, {
    RequestDetails? details,
  }) => _getByIds(
    ids,
    details: (details ?? RequestDetails.read()).copyWith(allowExpired: true),
  );

  /// Opens a live stream for all items in the given Id set.
  Stream<(List<T> items, Set<String> missingIds)> watchByIds(
    Set<String> ids, {
    RequestDetails? details,
  }) async* {
    await ready;
    yield* sourceList
        .watchByIds(
          WatchByIdsOperation<T>(
            operationId: generateOperationId(),
            itemIds: ids,
            details: details ?? RequestDetails.read(),
            createdAt: getTime(),
          ),
        )
        .map((result) {
          switch (result) {
            case ReadListSuccess<T>():
              final success = result.getOrRaise();
              return (success.items.toList(), success.missingItemIds);
            case ReadListFailure<T>():
              _log.info(
                'Failed to load $T with Ids $ids :: ${result.errorOrRaise()}',
              );
              return (<T>[], ids);
          }
        });
  }

  Future<(List<T> items, bool isStale)> _getItems({
    RequestDetails? details,
  }) async {
    await ready;
    final result = await sourceList.getItems(
      ReadListOperation(
        operationId: generateOperationId(),
        details: details ?? RequestDetails.read(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case ReadListSuccess<T>():
        return (result.itemsOrRaise(), result.isStale);
      case ReadListFailure<T>():
        return (<T>[], false);
    }
  }

  /// {@template Repository.getItems}
  /// Loads all items that match the given request [details], or the default
  /// [RequestDetails.read] object if not given.
  /// {@endtemplate}
  Future<List<T>> getItems({RequestDetails? details}) async {
    _assertNotDroppingStale(details, 'getItems', 'getItemsAllowExpired');
    return (await _getItems(details: details)).$1;
  }

  /// Loads all items matching [details], falling back to expired cached data
  /// if fresh data is unavailable.
  ///
  /// Returns `(items, isStale)` where `isStale` is `true` if `items` were
  /// served from an expired cache entry.
  Future<(List<T> items, bool isStale)> getItemsAllowExpired({
    RequestDetails? details,
  }) => _getItems(
    details: (details ?? RequestDetails.read()).copyWith(allowExpired: true),
  );

  /// {@template Repository.watchList}
  /// Opens a live stream for all items that match the given request [details],
  /// or the default [RequestDetails.read] object if not given.
  /// {@endtemplate}
  Stream<List<T>> watchList({RequestDetails? details}) async* {
    await ready;
    yield* sourceList
        .watchList(
          WatchListOperation<T>(
            operationId: generateOperationId(),
            details: details ?? RequestDetails.read(),
            createdAt: getTime(),
          ),
        )
        .map((result) {
          switch (result) {
            case ReadListSuccess<T>():
              return result.itemsOrRaise();
            case ReadListFailure<T>():
              return <T>[];
          }
        });
  }

  /// Persists the given item and returns the saved value if the write was
  /// successful.
  Future<T?> setItem(T item, {RequestDetails? details}) async {
    await ready;
    final result = await sourceList.setItem(
      WriteOperation<T>(
        operationId: generateOperationId(),
        item: item,
        details: details ?? RequestDetails.write(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case WriteSuccess<T>():
        return result.item;
      case WriteFailure<T>():
        return null;
    }
  }

  /// Persists all [items].
  Future<List<T>> setItems(Iterable<T> items, {RequestDetails? details}) async {
    await ready;
    final result = await sourceList.setItems(
      WriteListOperation<T>(
        operationId: generateOperationId(),
        items: items,
        details: details ?? RequestDetails.write(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case WriteListSuccess<T>():
        return result.items.toList();
      case WriteListFailure<T>():
        return <T>[];
    }
  }

  /// Removes the item associated with the given [id] from persistence.
  ///
  /// Returns `true` if the deletion succeeded, or `false` if it failed (for
  /// example, offline or server error, in which case it may be queued for
  /// retry according to the configured [RetryPolicy]).
  Future<bool> deleteItem(String id, {RequestDetails? details}) async {
    await ready;
    final result = await sourceList.deleteItem(
      DeleteOperation<T>(
        operationId: generateOperationId(),
        itemId: id,
        details: details ?? RequestDetails.delete(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case DeleteSuccess<T>():
        return true;
      case DeleteFailure<T>():
        _log.info('Failed to delete $T with Id $id :: ${result.message}');
        return false;
    }
  }

  /// Removes all items matching the given request [details] from persistence.
  ///
  /// Returns `true` if the deletion succeeded, or `false` if it failed.
  Future<bool> deleteItems({RequestDetails? details}) async {
    await ready;
    final result = await sourceList.deleteItems(
      DeleteListOperation<T>(
        operationId: generateOperationId(),
        details: details ?? RequestDetails.delete(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case DeleteSuccess<T>():
        return true;
      case DeleteFailure<T>():
        _log.info('Failed to delete $T items :: ${result.message}');
        return false;
    }
  }

  /// Clears all local data. Does not delete anything from any remote sources.
  Future<void> clear() async {
    await ready;
    await sourceList.clear();
  }

  /// Clears all local data cached against this request.
  Future<void> clearForRequest(RequestDetails details) async {
    await ready;
    await sourceList.clearForRequest(details);
  }

  /// Releases any open resources like stream subscriptions and any configured
  /// [RetryPolicy].
  @mustCallSuper
  Future<void> close() => sourceList.close();

  @override
  @mustCallSuper
  FutureOr<void> performInitialization() async {
    await sourceList.ready;
    markReady(null);
  }

  @override
  String toString() => 'Repository<$T>';
}

/// {@template MessageRepository}
/// A highly-typed adapter for a [Repository] that cleanly handles discrete
/// message/patch types (e.g. Freezed unions) for sending creation or update
/// operations securely over an untyped boundary, before being transformed into
/// the principal [T] object.
/// {@endtemplate}
class MessageRepository<T, M> extends Repository<T> {
  /// {@macro MessageRepository}
  MessageRepository(
    super.sourceList, {
    required this.messageBindings,
    super.loggerName,
    super.getTime,
  });

  /// The strongly-typed bindings detailing how your custom message serializes
  /// itself before being sent to the server.
  final Bindings<M> messageBindings;

  /// Sends a generic message structure which serves as either a creation
  /// or update depending on the evaluated presence of [targetId].
  Future<T?> sendMessage(
    M message, {
    String? targetId,
    RequestDetails? details,
  }) async {
    await ready;
    final result = await sourceList.sendMessage(
      SendMessageOperation<T>(
        operationId: generateOperationId(),
        message: MessagePayload<M>(message, messageBindings),
        targetId: targetId,
        details: details ?? RequestDetails.write(),
        createdAt: getTime(),
      ),
    );
    switch (result) {
      case WriteSuccess<T?>():
        return result.item;
      case WriteFailure<T?>():
        return null;
    }
  }
}
