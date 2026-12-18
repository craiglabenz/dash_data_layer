import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:data_layer/data_layer.dart';
import 'package:hive_ce/hive.dart';

/// {@template HiveOperationsPersistence}
/// Durable persistence engine for failed operations using Hive. This is most
/// suited for write operations which you want to try again later, such as to
/// provide offline support which queues up writes for when connectivity is
/// restored; even if that is after a fresh launch of the app.
/// {@endtemplate}
class HiveOperationsPersistence<T>
    with ReadinessMixin<void>
    implements OperationPersistence<T> {
  /// {@macro HiveOperationsPersistence}
  HiveOperationsPersistence({
    required this.name,
    required this.hiveInit,
    required this.bindings,
    HiveInterface? hive,
    this.scheduler = const RealScheduler(),
    this.maxWait,
    DateTime Function()? getTime,
  }) : _hive = hive ?? Hive,
       _getTime = getTime ?? DateTime.now {
    initialize();
  }

  /// Unique base name for the Hive boxes.
  ///
  /// This will be used to create two boxes:
  /// - `[name]_saved` for operations to be retried later (e.g. on
  ///    reconnection).
  /// - `[name]_scheduled` for operations with an active backoff timer.
  final String name;

  /// Future which should resolve when Hive is initialized.
  final Future<void> hiveInit;

  /// Serialization bindings for [T].
  final Bindings<T> bindings;

  final HiveInterface _hive;

  /// Scheduler for retry timers.
  final Scheduler scheduler;

  /// Optional maximum backoff wait duration applied when scheduling retries.
  final Duration? maxWait;

  final DateTime Function() _getTime;

  /// Persistence for failed operations which should not be rescheduled on
  /// account of the app having no reason to expect they will magically succeed
  /// at an arbitrary point in the future. Instead of being scheduled, these
  /// operations will be held until they are asked for.
  ///
  /// In practice, this means operations which failed due to connectivity
  /// reasons, further implying that when connectivity is restored, they will
  /// be requested via [getOperations].
  late final Box<String> _savedBox;

  /// Persistence for failed operations which should be periodically rescheduled
  /// via standard exponential backoff mechanisms.
  late final Box<String> _scheduledBox;

  final _streamController = StreamController<Operation<T>>.broadcast();
  final _retryTimers = <ITimer>[];

  @override
  FutureOr<void> performInitialization() async {
    await hiveInit;
    _savedBox = await _hive.openBox<String>('${name}_saved');
    _scheduledBox = await _hive.openBox<String>('${name}_scheduled');

    // Re-schedule any operations found in the scheduled box, honoring any
    // remaining wall-clock time until `nextRetryAt`.
    for (final key in _scheduledBox.keys.cast<String>()) {
      final raw = _scheduledBox.get(key);
      if (raw == null) continue;
      final payload = jsonDecode(raw) as Json;
      final opJson = payload['operation']! as Json;
      final operation = Operation<T>.fromJson(
        opJson,
        (obj) => bindings.fromJson(obj! as Json),
      );

      final Duration delay;
      final nextRetryAtRaw = payload['nextRetryAt'] as String?;
      if (nextRetryAtRaw != null) {
        final nextRetryAt = DateTime.parse(nextRetryAtRaw);
        final remaining = nextRetryAt.difference(_getTime());
        delay = remaining <= Duration.zero ? Duration.zero : remaining;
      } else {
        final storedMaxWaitMicros = payload['maxWaitMicros'] as int?;
        final effectiveMaxWait = storedMaxWaitMicros != null
            ? Duration(microseconds: storedMaxWaitMicros)
            : maxWait;
        delay = _computeBackoff(operation, maxWait: effectiveMaxWait);
      }
      _scheduleWithDelay(operation, delay);
    }
    markReady(null);
  }

  Duration _computeBackoff(Operation<T> operation, {Duration? maxWait}) {
    Duration wait = Duration(
      seconds: pow(2, min(operation.attemptNumber, 30)).toInt(),
    );
    final effectiveMaxWait = maxWait ?? this.maxWait;
    if (effectiveMaxWait != null && effectiveMaxWait < wait) {
      wait = effectiveMaxWait;
    }
    return wait;
  }

  @override
  Future<void> save(Operation<T> operation) async {
    await ready;
    final op = operation.retry<Operation<T>>();
    await _savedBox.put(
      op.operationId,
      jsonEncode(op.toJson(bindings.toJson)),
    );
    await _scheduledBox.delete(op.operationId);
  }

  @override
  Future<void> schedule(Operation<T> operation, {Duration? maxWait}) async {
    await ready;
    final effectiveMaxWait = maxWait ?? this.maxWait;
    final wait = _computeBackoff(operation, maxWait: effectiveMaxWait);
    final nextRetryAt = _getTime().add(wait);
    final payload = <String, Object?>{
      'operation': operation.toJson(bindings.toJson),
      'nextRetryAt': nextRetryAt.toIso8601String(),
      if (effectiveMaxWait != null)
        'maxWaitMicros': effectiveMaxWait.inMicroseconds,
    };
    await _scheduledBox.put(operation.operationId, jsonEncode(payload));
    await _savedBox.delete(operation.operationId);
    _scheduleWithDelay(operation, wait);
  }

  void _scheduleWithDelay(Operation<T> operation, Duration delay) {
    _retryTimers.add(
      scheduler.schedule(
        delay,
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
  }) async {
    await ready;
    final operations = <Operation<T>>[];

    if (saved) {
      for (final key in _savedBox.keys.cast<String>()) {
        final raw = _savedBox.get(key);
        if (raw != null) {
          final json = jsonDecode(raw) as Json;
          operations.add(
            Operation<T>.fromJson(
              json,
              (obj) => bindings.fromJson(obj! as Json),
            ),
          );
        }
      }
    }

    if (scheduled) {
      for (final key in _scheduledBox.keys.cast<String>()) {
        final raw = _scheduledBox.get(key);
        if (raw != null) {
          final payload = jsonDecode(raw) as Json;
          final opJson = payload['operation']! as Json;
          operations.add(
            Operation<T>.fromJson(
              opJson,
              (obj) => bindings.fromJson(obj! as Json),
            ),
          );
        }
      }
    }

    return operations;
  }

  @override
  Future<void> markComplete(Operation<T> operation) async {
    await ready;
    await Future.wait([
      _savedBox.delete(operation.operationId),
      _scheduledBox.delete(operation.operationId),
    ]);
  }

  @override
  Future<void> clear() async {
    await ready;
    for (final timer in _retryTimers) {
      if (!timer.isCompleted) {
        timer.cancel();
      }
    }
    _retryTimers.clear();
    await Future.wait([
      _savedBox.clear(),
      _scheduledBox.clear(),
    ]);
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
    if (isReady) {
      await Future.wait([
        _savedBox.close(),
        _scheduledBox.close(),
      ]);
    }
  }
}
