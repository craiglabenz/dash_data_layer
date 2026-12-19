import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:data_layer/data_layer.dart';
import 'package:data_layer_firestore/data_layer_firestore.dart';
import 'package:data_layer_firestore_admin/data_layer_firestore_admin.dart';
import 'package:data_layer_flutter/data_layer_flutter.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:docs_snippets/getting_started_snippets.dart';
import 'package:docs_snippets/models.dart';
import 'package:google_cloud_firestore/google_cloud_firestore.dart' as admin;

Future<void> packagesExamples({
  required Future<void> hiveInit,
  required RestSource<User> restSource,
}) async {
  final userBindings = sharedUserBindings;

  // #docregion hive_source_setup
  final hiveSource = HiveSource<User>(
    bindings: userBindings,
    hiveInit: hiveInit,
    boxName: 'users_cache',
    ttl: const Duration(minutes: 5),
  );
  // #enddocregion hive_source_setup

  // #docregion hive_retry_persistence
  final retryPolicy = DefaultRetryPolicy<User>(
    maxRetries: 3,
    readsPersistence: InMemoryOperationPersistence<User>(),
    writesPersistence: HiveOperationsPersistence<User>(
      name: 'user_write_retries',
      hiveInit: hiveInit,
      bindings: userBindings,
    ),
  );
  // #enddocregion hive_retry_persistence

  // #docregion flutter_connectivity_setup
  final userRepository = UserRepository(
    SourceList<User>(
      bindings: userBindings,
      connectivityService: ConnectivityPlusStream(),
      retryPolicy: retryPolicy,
      sources: [hiveSource, restSource],
    ),
  );
  // #enddocregion flutter_connectivity_setup

  // #docregion firestore_source_setup
  final firestoreSource = FirestoreSource<User>(
    FirebaseFirestore.instance,
    bindings: userBindings,
    collectionName: 'users',
    onCreateServerTimestampFields: ['createdAt'],
    onUpdateServerTimestampFields: ['updatedAt'],
  );

  // Untyped merge directly into a Firestore document
  await firestoreSource.raw('user-123', {
    'lastSeenAt': FieldValue.serverTimestamp(),
  });
  // #enddocregion firestore_source_setup

  final myModelBindings = MyModel.bindings;

  // #docregion firestore_admin_source_setup
  final firestore = admin.Firestore(
    settings: const admin.Settings(projectId: 'my-project'),
  );

  final source = FirestoreAdminSource<MyModel>(
    firestore,
    bindings: myModelBindings,
    collectionName: 'my_collection',
    onCreateServerTimestampFields: ['createdAt'],
    onUpdateServerTimestampFields: ['updatedAt'],
  );

  // Perform an untyped merge directly into a document
  await source.raw('doc_123', {'status': 'processed'});
  // #enddocregion firestore_admin_source_setup
}
