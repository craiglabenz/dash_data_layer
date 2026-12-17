import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

enum LogCategory {
  operation('Operation'),
  retry('Retry'),
  connectivity('Connectivity'),
  source('Source'),
  server('Server'),
  dataLayer('DataLayer');

  const LogCategory(this.label);
  final String label;
}

class OperationLogEntry {
  OperationLogEntry({
    required this.timestamp,
    required this.category,
    required this.title,
    this.detail,
    this.isError = false,
  });

  final DateTime timestamp;
  final LogCategory category;
  final String title;
  final String? detail;
  final bool isError;
}

/// Captures both high-level app/operation events and internal `package:logging`
/// records from `data_layer` so users can inspect everything happening under
/// the hood.
class OperationLogStore extends ChangeNotifier {
  OperationLogStore({this.maxEntries = 250});

  final int maxEntries;
  final _entries = <OperationLogEntry>[];
  StreamSubscription<LogRecord>? _logSub;

  List<OperationLogEntry> get entries => List.unmodifiable(_entries);

  void attachToRootLogger() {
    _logSub?.cancel();
    Logger.root.level = Level.FINE;
    _logSub = Logger.root.onRecord.listen(_handleLogRecord);
  }

  void _handleLogRecord(LogRecord record) {
    final msg = record.message;
    final logger = record.loggerName;

    LogCategory category = LogCategory.dataLayer;
    bool isError = record.level >= Level.WARNING;

    if (msg.contains('retry') ||
        msg.contains('Retry') ||
        msg.contains('Reconnected') ||
        msg.contains('Abandoning') ||
        logger.contains('RetryPolicy')) {
      category = LogCategory.retry;
    } else if (msg.contains('offline') || msg.contains('Connectivity')) {
      category = LogCategory.connectivity;
      if (msg.contains('offline')) isError = true;
    }

    add(
      OperationLogEntry(
        timestamp: record.time,
        category: category,
        title: '[$logger] $msg',
        isError: isError,
      ),
    );
  }

  void add(OperationLogEntry entry) {
    _entries.insert(0, entry);
    if (_entries.length > maxEntries) {
      _entries.removeRange(maxEntries, _entries.length);
    }
    notifyListeners();
  }

  void log(
    LogCategory category,
    String title, {
    String? detail,
    bool isError = false,
  }) {
    add(
      OperationLogEntry(
        timestamp: DateTime.now(),
        category: category,
        title: title,
        detail: detail,
        isError: isError,
      ),
    );
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _logSub?.cancel();
    super.dispose();
  }
}
