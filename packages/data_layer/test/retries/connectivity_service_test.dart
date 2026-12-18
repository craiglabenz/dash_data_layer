import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:test/test.dart';

class _AsyncConnectivityService extends ConnectivityService {
  final controller = StreamController<bool>.broadcast();
  final initialCompleter = Completer<bool>();

  @override
  Stream<bool> get onConnectivityChanged => controller.stream;

  @override
  Future<bool> get isConnected => initialCompleter.future;

  @override
  void dispose() => controller.close();
}

void main() {
  group('ConnectivityService.listen', () {
    test(
      'automatically emits initial isConnected value to new listeners',
      () async {
      final service = FakeConnectivityService(true);
      final received = <bool>[];
      final sub = service.listen(received.add);

      await Future<void>.delayed(Duration.zero);
      expect(received, [true]);

      service.setConnectivity(false);
      await Future<void>.delayed(Duration.zero);
      expect(received, [true, false]);

      await sub.cancel();
      service.dispose();
    });

    test(
      'does not double-emit if onConnectivityChanged fires before isConnected',
      () async {
      final service = _AsyncConnectivityService();
      final received = <bool>[];
      final sub = service.listen(received.add);

      service.controller.add(true);
      service.initialCompleter.complete(true);
      await Future<void>.delayed(Duration.zero);

      expect(received, [true]);

      await sub.cancel();
      service.dispose();
    });

    test(
      'does not emit initial value if cancelled before isConnected resolves',
      () async {
      final service = _AsyncConnectivityService();
      final received = <bool>[];
      final sub = service.listen(received.add);

      await sub.cancel();
      service.initialCompleter.complete(true);
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty);
      service.dispose();
    });
  });
}
