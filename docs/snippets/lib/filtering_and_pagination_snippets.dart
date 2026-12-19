import 'package:data_layer/data_layer.dart';
import 'package:docs_snippets/getting_started_snippets.dart';
import 'package:docs_snippets/models.dart';

// #docregion filter_definition
class AuthoredByFilter extends Filter {
  const AuthoredByFilter(this.authorId);

  final String authorId;

  @override
  CacheKey get cacheKey => 'authored-by-$authorId';

  @override
  Json toJson() => {'authoredBy': authorId};

  @override
  Params toParams() => {'authoredBy': authorId};
}
// #enddocregion filter_definition

// #docregion local_filter_definition
class ActiveUserFilter extends Filter implements LocalFilter<User> {
  const ActiveUserFilter();

  @override
  bool matches(User item) => item.isActive;

  @override
  CacheKey get cacheKey => 'active-users';

  @override
  Json toJson() => {'isActive': true};

  @override
  Params toParams() => {'isActive': 'true'};
}
// #enddocregion local_filter_definition

Future<void> filteringAndPaginationExamples(
  Repository<Post> postRepository,
  UserRepository userRepository,
) async {
  // #docregion filter_usage
  final posts = await postRepository.getItems(
    details: RequestDetails(
      filter: const AuthoredByFilter('user-42'),
    ),
  );
  // #enddocregion filter_usage

  // #docregion local_filter_all_local
  // Evaluates `matches` across all locally cached users:
  final cachedActiveUsers = await userRepository.getItems(
    details: RequestDetails(
      requestType: .allLocal,
      filter: const ActiveUserFilter(),
    ),
  );
  // #enddocregion local_filter_all_local

  // #docregion pagination_usage
  // Page-based (limit / offset)
  final page1 = await userRepository.getItems(
    details: RequestDetails(
      filter: const ActiveUserFilter(),
      pagination: Pagination.page(1, pageSize: 20),
    ),
  );

  // Cursor-based ("start after this token")
  final nextBatch = await userRepository.getItems(
    details: RequestDetails(
      pagination: Pagination.cursor('cursor-abc', pageSize: 20),
    ),
  );
  // #enddocregion pagination_usage
}
