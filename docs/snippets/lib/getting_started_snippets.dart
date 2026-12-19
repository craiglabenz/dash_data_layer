import 'package:data_layer/data_layer.dart';
import 'package:data_layer_flutter/data_layer_flutter.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:docs_snippets/models.dart';
import 'package:uuid/uuid.dart';

// #docregion repository_subclass
class UserRepository extends Repository<User> {
  UserRepository(super.sourceList);
}
// #enddocregion repository_subclass

void bindingsExamples() {
  // #docregion bindings_basic
  final userBindings = Bindings<User>(
    fromJson: User.fromJson,
    toJson: (user) => user.toJson(),
    getId: (user) => user.id,
  );
  // #enddocregion bindings_basic

  // #docregion bindings_creation
  final creatableUserBindings = CreationBindings<User>(
    fromJson: User.fromJson,
    toJson: (user) => user.toJson(),
    getId: (user) => user.id,
    save: (user) => user.id != null
        ? user
        : user.copyWith(id: const Uuid().v4()),
  );
  // #enddocregion bindings_creation
}

void instantiateExamples(RestApi restClient, Future<void> hiveInit) {
  final userBindings = sharedUserBindings;

  // #docregion repository_instantiate
  final userRepository = UserRepository(
    SourceList<User>(
      bindings: userBindings,
      sources: [
        LocalMemorySource<User>(bindings: userBindings),
        RestSource<User>(
          bindings: userBindings,
          getListUrl: () => ApiUrl(path: '/users'),
          getDetailUrl: (id) => ApiUrl(path: '/users/$id'),
          restApi: restClient,
        ),
      ],
    ),
  );
  // #enddocregion repository_instantiate

  // #docregion repository_with_retries
  final offlineUserRepository = UserRepository(
    SourceList<User>(
      bindings: userBindings,
      connectivityService: ConnectivityPlusStream(),
      retryPolicy: DefaultRetryPolicy<User>(
        readsPersistence: InMemoryOperationPersistence<User>(),
        writesPersistence: HiveOperationsPersistence<User>(
          name: 'user_write_retries',
          hiveInit: hiveInit,
          bindings: userBindings,
        ),
        maxRetries: 3,
      ),
      sources: [
        HiveSource<User>(
          bindings: userBindings,
          hiveInit: hiveInit,
          boxName: 'users_cache',
          ttl: const Duration(minutes: 5),
        ),
        RestSource<User>(
          bindings: userBindings,
          getListUrl: () => ApiUrl(path: '/users'),
          getDetailUrl: (id) => ApiUrl(path: '/users/$id'),
          restApi: restClient,
        ),
      ],
    ),
  );
  // #enddocregion repository_with_retries
}
