import 'dart:async';
import 'dart:math';

import 'package:data_layer/data_layer.dart';
import 'package:meta/meta.dart';

/// {@template OperationPersistence}
/// Persistence engine for failed operations, powering retry at a later time.
/// This may involve durable persistence to retry even after the app is killed
/// and relaunched (for certain writes), or may only be in-memory for
/// short-lived retries (like reads).
/// {@endtemplate}
abstract class OperationPersistence<T> {
  /// {@macro OperationPersistence}
  const OperationPersistence();

  /// Saves a [Operation] to retry later. This operation will not be
  /// automatically retried; it is up to the caller to schedule retries.
  Future<void> save(Operation<T> operation);

  /// Schedules a [Operation] to be retried later. Exponential backoff
  /// is used if the operation has failed multiple times.
  Future<void> schedule(Operation<T> operation, {Duration? maxWait});

  /// Stream of [Operation]s whose time to retry has come. It is the
  /// job of the [RetryPolicy] to subscribe to this stream and ferry each
  /// emitted [Operation] back to the [SourceList].
  Stream<Operation<T>> onRetryOperation();

  /// Retrieves persisted operations without removing them.
  ///
  /// Set [saved] to include connectivity-failed operations stored via [save],
  /// and [scheduled] to include backoff-scheduled operations stored via
  /// [schedule]. Operations remain persisted until [markComplete] or [clear]
  /// is called.
  Future<List<Operation<T>>> getOperations({
    bool saved = true,
    bool scheduled = true,
  });

  /// Releases all resources.
  Future<void> close();

  /// Resolves when this persistence engine is initialized and ready.
  Future<void> get ready => Future<void>.value();

  /// Removes [operation] from persistence after it has succeeded or been
  /// abandoned.
  Future<void> markComplete(Operation<T> operation);

  /// Cancels any scheduled retry timers and removes all saved and scheduled
  /// operations from persistence.
  Future<void> clear();
}

/// Lightweight in-memory persistence engine for failed operations. This is
/// suitable for short-lived retries (like reads) but not durable persistence
/// for retries after app restarts (for certain writes).
///
/// To reiterate: when the user kills the app, all data persisted here will be
/// lost. If you are using this class, this should be desired.
class InMemoryOperationPersistence<T> implements OperationPersistence<T> {
  /// {@macro InMemoryOperationPersistence}
  InMemoryOperationPersistence([this._scheduler = const RealScheduler()]);

  /// Test-friendly constructor.
  @visibleForTesting
  factory InMemoryOperationPersistence.test() =>
      InMemoryOperationPersistence(TestFriendlyScheduler());

  final _retryTimers = <ITimer>[];
  final _savedOperations = <String, Operation<T>>{};
  final _scheduledOperations = <String, Operation<T>>{};
  final _streamController = StreamController<Operation<T>>.broadcast();

  final Scheduler _scheduler;

  @override
  Future<void> save(Operation<T> operation) async {
    final op = operation.retry<Operation<T>>();
    _savedOperations[op.operationId] = op;
    _scheduledOperations.remove(op.operationId);
  }

  @override
  Future<void> schedule(Operation<T> operation, {Duration? maxWait}) async {
    Duration wait = Duration(
      seconds: pow(2, min(operation.attemptNumber, 30)).toInt(),
    );

    if (maxWait != null && maxWait < wait) {
      wait = maxWait;
    }

    _scheduledOperations[operation.operationId] = operation;
    _savedOperations.remove(operation.operationId);
    _retryTimers.add(
      _scheduler.schedule(
        wait,
        () {
          if (!_streamController.isClosed) {
            _streamController.add(operation.retry());
          }
        },
      ),
    );
  }

  @override
  Stream<Operation<T>> onRetryOperation() => _streamController.stream;

  @override
  Future<List<Operation<T>>> getOperations({
    bool saved = true,
    bool scheduled = true,
  }) {
    final results = <Operation<T>>[];
    if (saved) {
      results.addAll(
        _savedOperations.values.map<Operation<T>>((op) => op.copyWith()),
      );
    }
    if (scheduled) {
      results.addAll(
        _scheduledOperations.values.map<Operation<T>>((op) => op.copyWith()),
      );
    }
    return Future.value(results);
  }

  @override
  Future<void> get ready => Future<void>.value();

  @override
  Future<void> markComplete(Operation<T> operation) async {
    _savedOperations.remove(operation.operationId);
    _scheduledOperations.remove(operation.operationId);
  }

  @override
  Future<void> clear() async {
    for (final timer in _retryTimers) {
      if (!timer.isCompleted) {
        timer.cancel();
      }
    }
    _retryTimers.clear();
    _savedOperations.clear();
    _scheduledOperations.clear();
  }

  @override
  Future<void> close() async {
    for (final timer in _retryTimers) {
      if (!timer.isCompleted) {
        timer.cancel();
      }
    }
    _retryTimers.clear();
    await _streamController.close();
  }
}
