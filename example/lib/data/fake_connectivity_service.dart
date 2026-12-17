import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:example/data/log_store.dart';
import 'package:flutter/foundation.dart';

/// A fake [ConnectivityService] that never measures real network connectivity.
/// Instead, it starts online (`true`) and lies about being offline whenever
/// toggled from the UI.
class ToggleableConnectivityService extends ConnectivityService
    with ChangeNotifier {
  ToggleableConnectivityService(this._logStore, {bool initialOnline = true})
    : _isOnline = initialOnline;

  final OperationLogStore _logStore;
  final _controller = StreamController<bool>.broadcast();
  bool _isOnline;

  bool get isOnline => _isOnline;

  @override
  Future<bool> get isConnected => Future<bool>.value(_isOnline);

  void setOnline(bool online) {
    if (_isOnline == online) return;
    _isOnline = online;
    _logStore.log(
      LogCategory.connectivity,
      online
          ? 'Fake connectivity toggled ONLINE — notifying SourceList'
          : 'Fake connectivity toggled OFFLINE — remote ops will fail & queue',
      isError: !online,
    );
    _controller.add(_isOnline);
    notifyListeners();
  }

  @override
  StreamSubscription<bool> listen(void Function(bool) fn) {
    return _controller.stream.listen(fn);
  }

  @override
  void dispose() {
    unawaited(_controller.close());
    super.dispose();
  }
}
