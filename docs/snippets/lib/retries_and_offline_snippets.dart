import 'package:data_layer/data_layer.dart';
import 'package:data_layer_flutter/data_layer_flutter.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:docs_snippets/getting_started_snippets.dart';
import 'package:docs_snippets/models.dart';
import 'package:logging/logging.dart';

Future<void> retriesAndOfflineExamples({
  required Future<void> hiveInit,
  required HiveSource<User> hiveSource,
  required RestSource<User> restSource,
  required UserRepository userRepository,
  required Logger logger,
}) async {
  final userBindings = sharedUserBindings;

  // #docregion retry_policy_setup
  final retryPolicy = DefaultRetryPolicy<User>(
    maxRetries: 3,
    maxWait: const Duration(seconds: 30),
    readsPersistence: InMemoryOperationPersistence<User>(),
    writesPersistence: HiveOperationsPersistence<User>(
      name: 'user_write_retries',
      hiveInit: hiveInit,
      bindings: userBindings,
    ),
  );

  final sourceList = SourceList<User>(
    bindings: userBindings,
    connectivityService: ConnectivityPlusStream(),
    retryPolicy: retryPolicy,
    sources: [hiveSource, restSource],
  );
  // #enddocregion retry_policy_setup

  // #docregion retry_events_listener
  retryPolicy.events.listen((event) {
    switch (event) {
      case RetryQueuedEvent(:final operation, :final reason):
        logger.info('Queued ${operation.type} ($reason)');
      case RetryReconnectingEvent(:final operations):
        logger.info('Replaying ${operations.length} queued operations');
      case RetryCompletedEvent(:final operation):
        logger.info('Retry succeeded for ${operation.type}');
      default:
        break;
    }
  });
  // #enddocregion retry_events_listener

  const user = User(name: 'Ada Lovelace');

  // #docregion retry_opt_out
  await userRepository.setItem(
    user,
    details: RequestDetails.write(shouldRetry: false),
  );
  // #enddocregion retry_opt_out
}
