import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:docs_snippets/models.dart';

void architectureExamples(Future<void> hiveInit, RestApi restClient) {
  final userBindings = sharedUserBindings;

  // #docregion source_list_basic
  final sourceList = SourceList<User>(
    bindings: userBindings,
    sources: [
      HiveSource<User>(
        bindings: userBindings,
        hiveInit: hiveInit,
        boxName: 'users_cache',
      ), // Local cache (read first)
      RestSource<User>(
        bindings: userBindings,
        getListUrl: () => ApiUrl(path: '/users'),
        getDetailUrl: (id) => ApiUrl(path: '/users/$id'),
        restApi: restClient,
      ), // Remote backend (authoritative)
    ],
  );
  // #enddocregion source_list_basic
}
