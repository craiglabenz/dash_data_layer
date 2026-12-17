---
name: data-layer-reading-stale-data
description: Configure Repository and SourceList to fall back to expired (stale) local cache data when offline or when remote sources fail, and how to disable it for sensitive reads.
metadata:
  last_modified: Wed, 16 Dec 2026 15:34:00 GMT

---

When cached data in a `LocalSource` has passed its `ttl`, normal reads treat it as a cache miss and hit remote sources. If the device is offline (e.g., airplane mode) or the remote source fails, you can configure `SourceList` or individual `RequestDetails` to fall back to expired local data via `allowExpired` instead of returning a failure.

### 1. Configure `Repository` and `SourceList`

Set `allowExpiredByDefault: true` on the `SourceList` passed to your `Repository` (alongside a `ConnectivityService` if you want offline detection before attempting remote calls):

```dart
class PostRepository extends Repository<Post> {
  PostRepository({
    required ConnectivityService connectivityService,
    required RestApi restApi,
  }) : super(
         SourceList<Post>(
           bindings: postBindings,
           connectivityService: connectivityService,
           allowExpiredByDefault: true,
           sources: [
             LocalMemorySource<Post>(ttl: const Duration(minutes: 5)),
             RestSource<Post>(
               bindings: postBindings,
               getDetailUrl: (id) => ApiUrl(path: '/posts/$id'),
               getListUrl: () => const ApiUrl(path: '/posts'),
               restApi: restApi,
             ),
           ],
         ),
       );
}
```

### 2. How it behaves at runtime

- **Online + expired cache**: `SourceList` still skips expired local entries on its first pass and fetches fresh data from the remote source (`result.isStale == false`).
- **Offline or remote failure + expired cache**: `SourceList` falls back to `LocalSource`s with `allowExpired: true` (even for `RequestType.refresh`) and returns the cached data with `result.isStale == true`.
- **Offline + no cached data at all**: `SourceList` returns the original `ReadFailure` / `ReadListFailure` (e.g., `FailureReason.connectivity`), not `ReadSuccess(null)`.

You can inspect `isStale` on `ReadSuccess` and `ReadListSuccess` to surface an offline/stale indicator in your UI:

```dart
final result = await postRepository.getItems();
if (result case ReadListSuccess(:final items, :final isStale)) {
  if (isStale) {
    // Show "Offline — showing cached posts" banner
  }
  renderPosts(items);
}
```

### 3. Disabling stale fallback when accuracy is critical

For scenarios where stale data is **unacceptable** (e.g., bank balances, live inventory, permissions, or checkout totals) and your offline UI should show an empty/error state instead:

- **Repository-wide**: Leave `allowExpiredByDefault` as `false` (the default) on `SourceList`, and only opt into `RequestDetails.read(allowExpired: true)` on non-critical reads.
- **Per-request override**: Even if `allowExpiredByDefault: true` is set on `SourceList`, explicitly pass `allowExpired: false` on `RequestDetails.read(...)` to guarantee no expired data is returned:

```dart
final result = await accountRepository.getById(
  accountId,
  details: RequestDetails.read(allowExpired: false),
);

switch (result) {
  case ReadSuccess(:final item):
    renderBalance(item);
  case ReadFailure(:final reason, :final message):
    // Device is offline or remote failed — show empty/offline error state
    showOfflineError(reason, message);
}
```
