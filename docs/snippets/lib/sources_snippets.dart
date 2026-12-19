import 'package:data_layer/data_layer.dart';
import 'package:docs_snippets/models.dart';

class MyDbCache<T> extends InMemoryPersistence<T> {
  MyDbCache(String name);
}

// #docregion custom_remote_source
abstract class CustomRemoteSource extends Source<User> {
  CustomRemoteSource({super.bindings});

  @override
  SourceType get sourceType => SourceType.remote;

  // Override the CRUD methods your backend supports...
}
// #enddocregion custom_remote_source

abstract class RpcClient {
  Future<MyModel> getModelById(String id);
}

// #docregion proxy_source_serverpod
class MyModelRepository extends Repository<MyModel> {
  MyModelRepository(RpcClient rpcClient)
    : super(
        SourceList<MyModel>(
          bindings: MyModel.bindings,
          sources: [
            LocalMemorySource<MyModel>(bindings: MyModel.bindings),
            ProxySource<MyModel>(
              sourceType: SourceType.remote,
              bindings: MyModel.bindings,
              getByIdHandler: (ReadOperation<MyModel> op) =>
                  rpcClient.getModelById(op.itemId),
            ),
          ],
        ),
      );
}
// #enddocregion proxy_source_serverpod

void sourcesExamples(String myToken) {
  final userBindings = sharedUserBindings;

  // #docregion local_memory_source
  final localSource = LocalMemorySource<User>(
    bindings: userBindings,
    ttl: const Duration(minutes: 5),
  );
  // #enddocregion local_memory_source

  // #docregion local_source_builders
  final customLocalSource = LocalSource.builders<User>(
    itemCache: (name) => MyDbCache<User>('users_$name'),
    stringSetCache: (name) => MyDbCache<Set<String>>('users_$name'),
    dateTimeCache: (name) => MyDbCache<DateTime>('users_$name'),
    bindings: userBindings,
    ttl: const Duration(minutes: 10),
  );
  // #enddocregion local_source_builders

  // #docregion rest_source_setup
  final restApi = RestApi(
    apiBaseUrl: 'https://api.example.com',
    headersBuilder: () => {
      'Authorization': 'Bearer $myToken',
    },
  );

  final restSource = RestSource<User>(
    bindings: userBindings,
    restApi: restApi,
    getListUrl: () => ApiUrl(path: '/users'),
    getDetailUrl: (id) => ApiUrl(path: '/users/$id'),
  );
  // #enddocregion rest_source_setup
}
