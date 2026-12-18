import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:logging/logging.dart';

part 'retry_policy.freezed.dart';

/// Lifecycle events emitted by a [RetryPolicy] so UIs and loggers can observe
/// offline queuing, reconnect replays, backoff triggers, and completions
/// without subclassing the policy.
@Freezed()
sealed class RetryEvent<T> with _$RetryEvent<T> {
  /// Emitted when a failed [operation] is queued for retry due to [reason].
  const factory RetryEvent.queued(
    Operation<T> operation,
    FailureReason reason,
  ) = RetryQueuedEvent<T>;

  /// Emitted when connectivity is restored and [operations] are about to be
  /// replayed.
  const factory RetryEvent.reconnecting(
    List<Operation<T>> operations,
  ) = RetryReconnectingEvent<T>;

  /// Emitted when a scheduled backoff timer fires for [operation].
  const factory RetryEvent.triggered(
    Operation<T> operation,
  ) = RetryTriggeredEvent<T>;

  /// Emitted when a retried [operation] succeeds or is abandoned and removed
  /// from persistence.
  const factory RetryEvent.completed(
    Operation<T> operation,
  ) = RetryCompletedEvent<T>;

  /// Emitted when all pending retries are cleared via [RetryPolicy.clear].
  const factory RetryEvent.cleared() = RetryClearedEvent<T>;
}

/// {@template RetryPolicy}
/// Policy for handling retries of failed requests.
/// {@endtemplate}
abstract class RetryPolicy<T> {
  /// {@macro RetryPolicy}
  const RetryPolicy({
    required this.maxRetries,
    this.maxWait,
  });

  /// Global maximum number of retries to attempt for any operation before
  /// abandoning the effort.
  ///
  /// A null value indicates that a specific operation is quite important and
  /// should be retried indefinitely.
  final int? maxRetries;

  /// If non-null, caps the wait time for an Operation's exponential backoff
  /// retry.
  final Duration? maxWait;

  /// Called by the [SourceList] when connectivity is reestablished. Should
  /// return all operations which failed due to connectivity issues, but not any
  /// operations which failed due to server errors, as exponential backoff will
  /// decide when they are retried.
  Future<List<Operation<T>>> onReconnected();

  /// Stream of [Operation<T>]s whose time to retry has come.
  Stream<Operation<T>> onRetryOperation();

  /// Triages a failed operation for possible retry.
  Future<void> storeOperationForRetry(
    Operation<T> operation,
    FailureReason reason,
  );

  /// Determines whether an operation should be retried.
  @mustCallSuper
  bool shouldRetry(Operation<T> operation, FailureReason reason) {
    if (!operation.details.shouldRetry) {
      return false;
    }
    return true;
  }

  /// Releases all resources.
  Future<void> close();

  /// Resolves when this policy and its persistence layers are ready.
  Future<void> get ready => Future<void>.value();

  /// Notifies the policy that a retried [operation] has completed (either
  /// succeeded or been abandoned) so it can be removed from durable storage.
  Future<void> markComplete(Operation<T> operation);

  /// Cancels any scheduled retry timers and removes all queued operations from
  /// persistence (for example, on user logout or full reset).
  Future<void> clear();

  /// Broadcast stream of [RetryEvent]s for observing retry lifecycle
  /// transitions in UIs or loggers without subclassing [RetryPolicy].
  Stream<RetryEvent<T>> get events => const Stream.empty();

  /// Snapshot of operations currently known to be pending retry.
  List<Operation<T>> get pendingOperations => const [];
}

/// {@macro RetryPolicy}
///
/// Flavor of [RetryPolicy] which triages failed operations based on two
/// parameters:
///   1. Whether the operation was a read or write
///   2. The reason for the failure, as provided by the *Failure object which is
///      the final parameter to each function.
///
/// This policy is designed to be simple and effective for most use cases.
class DefaultRetryPolicy<T> extends RetryPolicy<T> {
  /// Creates an instance of [DefaultRetryPolicy].
  DefaultRetryPolicy({
    required super.maxRetries,
    super.maxWait,
    OperationPersistence<T>? readsPersistence,
    OperationPersistence<T>? writesPersistence,
  }) : readsPersistence = readsPersistence ?? InMemoryOperationPersistence<T>(),
       writesPersistence =
           writesPersistence ?? InMemoryOperationPersistence<T>() {
    _readsSub = this.readsPersistence.onRetryOperation().listen(
      _retryOperation,
    );
    _writesSub = this.writesPersistence.onRetryOperation().listen(
      _retryOperation,
    );
  }

  StreamSubscription<Operation<T>>? _readsSub;
  StreamSubscription<Operation<T>>? _writesSub;

  final StreamController<Operation<T>> _retryController =
      StreamController<Operation<T>>.broadcast();

  final StreamController<RetryEvent<T>> _eventController =
      StreamController<RetryEvent<T>>.broadcast();

  final _pendingById = <String, Operation<T>>{};

  @override
  Stream<Operation<T>> onRetryOperation() => _retryController.stream;

  @override
  Stream<RetryEvent<T>> get events => _eventController.stream;

  @override
  List<Operation<T>> get pendingOperations =>
      List.unmodifiable(_pendingById.values);

  /// Continues the bucket brigade of passing [Operation]s up to the
  /// [SourceList].
  void _retryOperation(Operation<T> operation) {
    _pendingById[operation.operationId] = operation;
    if (!_eventController.isClosed) {
      _eventController.add(RetryTriggeredEvent<T>(operation));
    }
    if (!_retryController.isClosed) {
      _retryController.add(operation);
    }
  }

  /// Flavor of persistence used to store failed read operations.
  ///
  /// {@macro OperationPersistence}
  final OperationPersistence<T> readsPersistence;

  /// Flavor of persistence used to store failed write operations.
  ///
  /// {@macro OperationPersistence}
  final OperationPersistence<T> writesPersistence;

  final _log = Logger('DefaultRetryPolicy<$T>');

  @override
  Future<List<Operation<T>>> onReconnected() async {
    final ops = [
      ...await readsPersistence.getOperations(scheduled: false),
      ...await writesPersistence.getOperations(scheduled: false),
    ];
    for (final op in ops) {
      _pendingById[op.operationId] = op;
    }
    if (ops.isNotEmpty && !_eventController.isClosed) {
      _eventController.add(RetryReconnectingEvent<T>(ops));
    }
    return ops;
  }

  @override
  Future<void> storeOperationForRetry(
    Operation<T> operation,
    FailureReason reason,
  ) async {
    switch (reason) {
      case .connectivity:
        _pendingById[operation.operationId] = operation;
        await (operation.isRead
            ? readsPersistence.save(operation)
            : writesPersistence.save(operation));
        if (!_eventController.isClosed) {
          _eventController.add(RetryQueuedEvent<T>(operation, reason));
        }
      case .serverError:
        _pendingById[operation.operationId] = operation;
        await (operation.isRead
            ? readsPersistence.schedule(operation, maxWait: maxWait)
            : writesPersistence.schedule(operation, maxWait: maxWait));
        if (!_eventController.isClosed) {
          _eventController.add(RetryQueuedEvent<T>(operation, reason));
        }
      case .badRequest:
      // Do nothing
    }
  }

  @override
  bool shouldRetry(Operation<T> operation, FailureReason reason) {
    final superShouldRetry = super.shouldRetry(operation, reason);
    if (!superShouldRetry) {
      return false;
    }
    if (maxRetries != null && operation.attemptNumber >= maxRetries! + 1) {
      _log.fine('Abandoning $operation after $maxRetries retries');
      return false;
    }
    return switch (reason) {
      FailureReason.badRequest => false,
      FailureReason.connectivity || FailureReason.serverError => true,
    };
  }

  Future<void>? _readyFuture;

  @override
  Future<void> get ready => _readyFuture ??= _hydratePending();

  Future<void> _hydratePending() async {
    await Future.wait([
      readsPersistence.ready,
      writesPersistence.ready,
    ]);
    final persisted = [
      ...await readsPersistence.getOperations(),
      ...await writesPersistence.getOperations(),
    ];
    for (final op in persisted) {
      _pendingById.putIfAbsent(op.operationId, () => op);
    }
  }

  @override
  Future<void> markComplete(Operation<T> operation) async {
    final removed = _pendingById.remove(operation.operationId);
    await (operation.isRead
        ? readsPersistence.markComplete(operation)
        : writesPersistence.markComplete(operation));
    if (removed != null && !_eventController.isClosed) {
      _eventController.add(RetryCompletedEvent<T>(operation));
    }
  }

  @override
  Future<void> clear() async {
    _pendingById.clear();
    await Future.wait([
      readsPersistence.clear(),
      writesPersistence.clear(),
    ]);
    if (!_eventController.isClosed) {
      _eventController.add(RetryClearedEvent<T>());
    }
  }

  @override
  Future<void> close() async {
    await Future.wait([
      readsPersistence.close(),
      writesPersistence.close(),
      _readsSub?.cancel() ?? Future<void>.value(),
      _writesSub?.cancel() ?? Future<void>.value(),
      _retryController.close(),
      _eventController.close(),
    ]);
  }
}
