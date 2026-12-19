import 'package:data_layer/data_layer.dart';
import 'package:docs_snippets/getting_started_snippets.dart';
import 'package:docs_snippets/models.dart';

Future<void> loadingAndWritingExamples(UserRepository userRepository) async {
  // #docregion loading_basic
  // Single item by ID
  final user = await userRepository.getById('user-123');

  // Multiple items by IDs (returns found items + any missing IDs)
  final (users, missingIds) = await userRepository.getByIds({
    'user-1',
    'user-2',
    'user-3',
  });

  // List of items (optionally filtered and/or paginated)
  final activeUsers = await userRepository.getItems(
    details: RequestDetails(
      filter: const ActiveUsersFilter(),
      pagination: Pagination.page(1, pageSize: 20),
    ),
  );
  // #enddocregion loading_basic

  const userA = User(name: 'Ada Lovelace');
  const userB = User(name: 'Grace Hopper');

  // #docregion writing_and_deleting
  // Create or update a single item
  final saved = await userRepository.setItem(
    const User(name: 'Ada Lovelace'),
    details: RequestDetails.write(ttl: const Duration(minutes: 10)),
  );

  // Batch write
  final savedList = await userRepository.setItems([userA, userB]);

  // Delete by ID (returns true on success, false if failed/queued)
  final deleted = await userRepository.deleteItem('user-123');

  // Delete matching a request
  final batchDeleted = await userRepository.deleteItems(
    details: RequestDetails.delete(filter: const InactiveUsersFilter()),
  );
  // #enddocregion writing_and_deleting

  // #docregion request_details_copy_with
  final base = RequestDetails.read(
    requestType: .global,
    filter: const ActiveUsersFilter(),
  );

  // Force a refresh while keeping the same filter
  final refreshed = base.copyWith(requestType: .refresh);

  // Clear the filter explicitly
  final unfiltered = base.copyWith(filter: null);
  // #enddocregion request_details_copy_with
}
