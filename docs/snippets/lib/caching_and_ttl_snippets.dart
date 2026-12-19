import 'package:data_layer/data_layer.dart';
import 'package:docs_snippets/getting_started_snippets.dart';
import 'package:docs_snippets/models.dart';

Future<void> cachingAndTtlExamples(UserRepository userRepository) async {
  // #docregion caching_refresh
  final users = await userRepository.getItems(
    details: RequestDetails(
      requestType: .refresh,
      filter: const CreatedWithin(Duration(days: 7)),
    ),
  );
  // #enddocregion caching_refresh

  // #docregion caching_ttl
  await userRepository.setItem(
    const User(name: 'Ada Lovelace'),
    details: RequestDetails.write(ttl: const Duration(minutes: 5)),
  );
  // #enddocregion caching_ttl

  // #docregion caching_allow_expired
  // List read with staleness flag
  final (items, isListStale) = await userRepository.getItemsAllowExpired(
    details: RequestDetails.read(requestType: .global),
  );

  // Single-item read with staleness flag
  final (user, isItemStale) = await userRepository.getByIdAllowExpired(
    'user-01',
  );

  // Multi-ID read with missing IDs and staleness flag
  final (picks, missingIds, arePicksStale) = await userRepository
      .getByIdsAllowExpired({'user-01', 'user-04'});
  // #enddocregion caching_allow_expired

  final details = RequestDetails(filter: const ActiveUsersFilter());

  // #docregion caching_clear
  // Clear all local data for this repository
  await userRepository.clear();

  // Clear cached results for a single specific request
  await userRepository.clearForRequest(details);
  // #enddocregion caching_clear
}
