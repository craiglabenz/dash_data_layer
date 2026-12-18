import 'dart:async';

import 'package:meta/meta.dart';

/// {@template ConnectivityService}
/// Emits connectivity changes as a stream and future of the current status.
/// {@endtemplate}
abstract class ConnectivityService {
  /// Broadcast stream of live connectivity changes.
  ///
  /// Must be a broadcast stream (`StreamController<bool>.broadcast()`) because
  /// a single [ConnectivityService] is typically shared across multiple
  /// `SourceList` / `Repository` instances.
  ///
  /// Implementations only need to emit when connectivity changes; [listen]
  /// automatically delivers the initial [isConnected] value to new subscribers.
  Stream<bool> get onConnectivityChanged;

  /// Current device connectivity status.
  Future<bool> get isConnected;

  /// Subscribes to connectivity updates, automatically delivering the initial
  /// [isConnected] value once resolved (unless [onConnectivityChanged] already
  /// emitted or the subscription was cancelled).
  StreamSubscription<bool> listen(void Function(bool) fn) {
    assert(
      onConnectivityChanged.isBroadcast,
      '$runtimeType.onConnectivityChanged must be a broadcast stream '
      '(e.g. StreamController<bool>.broadcast()) so multiple SourceLists can '
      'share one ConnectivityService.',
    );
    var hasEmitted = false;
    var cancelled = false;

    final controller = StreamController<bool>();
    final sub = onConnectivityChanged.listen(
      (value) {
        hasEmitted = true;
        if (!controller.isClosed) {
          controller.add(value);
        }
      },
      onError: controller.addError,
      onDone: controller.close,
    );

    unawaited(
      isConnected.then(
        (initial) {
          if (!cancelled && !hasEmitted && !controller.isClosed) {
            hasEmitted = true;
            controller.add(initial);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(error, stackTrace);
          }
        },
      ),
    );

    controller.onCancel = () {
      cancelled = true;
      return sub.cancel();
    };
    return controller.stream.listen(fn);
  }

  /// Closes all resources.
  void dispose();
}

/// Signal that the device is offline.
class NoConnectivityException implements Exception {}

/// {@template FakeConnectivityService}
/// Testing-friendly fake of [ConnectivityService].
/// {@endtemplate}
final class FakeConnectivityService extends ConnectivityService {
  /// {@macro FakeConnectivityService}
  FakeConnectivityService([bool? initialValue])
    : _lastConnectivityUpdate = initialValue;

  final StreamController<bool> _connectivityUpdatesController =
      StreamController<bool>.broadcast();

  bool? _lastConnectivityUpdate;
  Completer<bool>? _initialCompleter;

  @override
  Stream<bool> get onConnectivityChanged =>
      _connectivityUpdatesController.stream;

  @override
  Future<bool> get isConnected {
    if (_lastConnectivityUpdate != null) {
      return Future.value(_lastConnectivityUpdate!);
    }
    _initialCompleter ??= Completer<bool>();
    return _initialCompleter!.future;
  }

  /// Publishes a synthetic connectivity value to any listeners. Testing-only.
  @visibleForTesting
  void setConnectivity(bool val) {
    _lastConnectivityUpdate = val;
    if (_initialCompleter != null && !_initialCompleter!.isCompleted) {
      _initialCompleter!.complete(val);
    }
    _connectivityUpdatesController.add(val);
  }

  @override
  void dispose() => _connectivityUpdatesController.close();
}
