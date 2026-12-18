---
name: data-layer-filtering-requests
description: Filters communicate intent to read a specific subset of data. For request-based reads (.global/.local/.refresh), filters are evaluated remotely; for .allLocal, opt-in LocalFilter<T> instances are evaluated client-side.
metadata:
  last_modified: Sat, 18 Apr 2026 1:52:50 GMT

---

Data Layer Filters declare an intent to receive a specific subset of all possible data, but do nothing on their own without a Remote source to correctly apply them to a network request.

```dart
final details = RequestDetails(
  filter: UserFilter(isActive: true), 
);
final users = await userRepository.getItems(details);
```

This works by implementing the `UserFilter`'s `toJson()` method and then having a Remote source call that method and attach the resulting map as query string parameters. Without connecting these dots, the `UserFilter` class would have no impact.

### Defining a Filter

Filters must also produce a deterministic hash value (`Object.hash` or an unmodified `filter.hashCode` are not suitable!) to contribute to Data Layer's request-based caching system. 

```dart
class UserFilter extends Filter {
  @override
  CacheKey get cacheKey => 'userfilter';

  @override
  Json toJson() => {'isActive': true};
}
```

When a filter's parameters are dynamic, that must be deterministically reflected in its `cacheKey`.

```dart
class AuthoredByFilter extends Filter {

  AuthoredByFilter(this.user);

  final User user;

  @override
  CacheKey get cacheKey => 'authored-by-${user.id}';

  @override
  Json toJson() => {'authoredBy': user.id};
}
```

### Combining filters with `ComboFilter`

Multiple filters can be combined—and nested—using `ComboFilter` with `BooleanLogic.and` or `BooleanLogic.or`:

```dart
final details = RequestDetails(
  filter: ComboFilter(
    [
      ActiveUsersFilter(),
      AdminUsersFilter(),
    ],
    BooleanLogic.and,
  ),
);
```

When using `FirestoreSource` or `FirestoreAdminSource`:
- **`BooleanLogic.and`**: Works with any `FirestoreFilter` / `FirestoreAdminFilter` (whether it overrides `apply()` or `toFirestoreFilter()`).
- **`BooleanLogic.or`** (and nested `AND` inside `OR`): Requires child filters to override `toFirestoreFilter()` returning a `cloud_firestore.Filter` (or `google_cloud_firestore.Filter`). Filters that only implement `toFirestoreFilter()` automatically inherit `apply()` as well, so they work in standalone, `AND`, and `OR` queries.

```dart
import 'package:cloud_firestore/cloud_firestore.dart' as cf show Filter;
import 'package:data_layer/data_layer.dart';
import 'package:data_layer_firestore/data_layer_firestore.dart';

class RoleFilter extends FirestoreFilter {
  const RoleFilter(this.role);

  final String role;

  @override
  cf.Filter toFirestoreFilter() => cf.Filter('role', isEqualTo: role);

  @override
  CacheKey get cacheKey => 'role-$role';

  @override
  Json toJson() => {'role': role};

  @override
  Params toParams() => {'role': role};
}

final orDetails = RequestDetails(
  filter: ComboFilter(
    [
      const RoleFilter('admin'),
      const RoleFilter('moderator'),
    ],
    BooleanLogic.or,
  ),
);
```

### When to use filters

Filters, like pagination and the `RequestType.allLocal` value, are only valid and allowed when calling `getItems`. You should also avoid using filters and `getItems` to load a specific set of known Ids. Instead, call `getById` or `getByIds`, which populate a `missingIds` field to clearly indicate when certain requested data could not be found.


### How filters work locally

For request-based reads (`RequestType.global`, `RequestType.local`, and `RequestType.refresh`), **filters are never evaluated locally.** Instead, values returned from the server are cached under the request's `cacheKey` (derived from its `filter` and `pagination`). When the exact same request is seen again, the cached result for that `cacheKey` is returned immediately.

#### Opt-in local evaluation with `LocalFilter<T>` on `RequestType.allLocal`

When you explicitly want to filter whatever records are already cached on-device (bypassing request caches via `RequestType.allLocal`), implement `LocalFilter<T>`:

```dart
class ActiveUserFilter extends Filter implements LocalFilter<User> {
  @override
  bool matches(User item) => item.isActive;

  @override
  CacheKey get cacheKey => 'active-users';

  @override
  Json toJson() => {'isActive': true};

  @override
  Params toParams() => {'isActive': 'true'};
}
```

- On `RequestType.allLocal`, `LocalSource.getItems` evaluates `filter.matches(item)` when `filter is LocalFilter<T>`, and asserts in debug mode if a non-`LocalFilter` is passed so filters are never silently ignored.
- **Why `LocalFilter<T>` is not evaluated on `RequestType.local`:** `.local` is still request-based and answers *"what did the server last return for this exact `cacheKey`?"*. Running `LocalFilter.matches` on `.local` would produce false cache hits from partial local data (such as a single record written via `setItem`) and prevent `.global` from falling through to the server for the complete matching dataset. Only `.allLocal` explicitly asks for a best-effort scan of locally cached records.
