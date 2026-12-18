---
name: data-layer-extracting-all-local-data
description: Load all locally cached records regardless of request caches using RequestType.allLocal, and optionally filter them client-side with LocalFilter<T>.
metadata:
  last_modified: Fri, 18 Dec 2026 14:00:00 GMT

---

If you ever want to load all locally held data, irrespective of the specific requests that originally led to those records being cached, use `RequestType.allLocal`:

```dart
final allUsers = await userRepository.getItems(
  details: RequestDetails(requestType: RequestType.allLocal),
);
```

The value `RequestType.allLocal` is only valid with the `getItems` method (and `watchList`), as its behavior is inherently contradictory and undefined in other scenarios. `Operation.validate()` will throw a `StateError` if you pass `RequestType.allLocal` to any other method.

## Filtering `.allLocal` results with `LocalFilter<T>`

To declaratively filter locally cached records on `.allLocal` (e.g., for offline search or local pickers), implement `LocalFilter<T>` on your `Filter`:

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

final activeCachedUsers = await userRepository.getItems(
  details: RequestDetails(
    requestType: RequestType.allLocal,
    filter: ActiveUserFilter(),
  ),
);
```

- When `operation.details.filter` implements `LocalFilter<T>`, `LocalSource.getItems` automatically filters the locally cached items via `filter.matches(item)`.
- Passing a plain `Filter` (that does **not** implement `LocalFilter<T>`) with `RequestType.allLocal` triggers a debug `AssertionError` so server-only filters are never silently ignored.

## Why `LocalFilter<T>` is NOT evaluated on `RequestType.local`

`RequestType.local` is **request-based**: it looks up the exact `RequestDetails.cacheKey` previously returned by a remote source. Evaluating `LocalFilter<T>` against `.local` requests would break request-based caching by causing **false cache hits / partial results**—if even one matching record happened to be cached (e.g. from `setItem` or another query), `.local` (and the local pass of `.global`) would return that single record as a cache hit instead of reporting a cache miss and fetching the complete matching set from the server.

Only `RequestType.allLocal` explicitly opts out of request-based caching to scan whatever is currently stored on-device, so `LocalFilter<T>` is exclusively evaluated on `.allLocal`.
