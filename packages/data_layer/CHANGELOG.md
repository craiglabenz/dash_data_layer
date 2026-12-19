# Changelog

## 0.1.0

- **Breaking:** Refactored `ConnectivityService` to a Template Method (`onConnectivityChanged` broadcast stream + concrete `listen()` handling initial `isConnected` emission and deduplication).
- **Breaking:** Replaced destructive `OperationPersistence.getSavedOperations()` with non-destructive `getOperations({bool saved = true, bool scheduled = true})`, `markComplete(op)`, and `clear()`.
- **Breaking:** Changed `Repository.deleteItem` and `Repository.deleteItems` to return `Future<bool>`.
- Added `Repository.getByIdAllowExpired`, `getByIdsAllowExpired`, and `getItemsAllowExpired` returning `isStale` metadata, plus `allowExpiredByDefault` and `RequestDetails.allowExpired` for stale-while-offline reads.
- Added `LocalFilter<T>` for opt-in client-side filtering on `RequestType.allLocal` requests.
- Added `RequestDetails.copyWith` (with explicit `null` support for nullable fields).
- Added `DefaultRetryPolicy.events` (`RetryEvent<T>` Freezed union) and `pendingOperations` for retry observability, and wired `Repository.close()` to tear down `SourceList` and `RetryPolicy`.

## 0.0.9+1

- Renames `skills/` directories and `SKILL.md` names to include the package prefix for `pkg:skills` (`skills get`) downloading.

## 0.0.9

- Renames `delete` to `deleteItem` for consistency.
- Adds `deleteItems` for multi-delete.

## 0.0.8

- Changes `sendMessage` return type from `T` to `T?`.

## 0.0.7

- Removes MessageMixin from DataContract, turning messages into a fully opt-in system.
- Refactored SourceList.sendMessage to check whether each Source mixes in MessageMixin.
- Adds `supportedOperations` to `DataContract` to allow sources to declare operation capabilities.
- Adds `WatchOperation`, `WatchListOperation`, and `WatchByIdsOperation` variants to `Operation`.

## 0.0.6+1

- README tweaks. No functional difference from 0.0.6.

## 0.0.6

- Adds `MessageRepository` for DTO pattern.

## 0.0.5

- Adds `forceInsert` to `RequestDetails` and `Operation`.

## 0.0.4

- Fixes bug where subsequent calls to `setItems` did not clear out any items which were no longer present in the incoming list.

## 0.0.3-rc.1

- Adds watch functions for sources capable of live updates

## 0.0.2-rc.1

- Adds retries for connectivity or server issues
- Updates DataContract methods to use `Operation` instances for improved
  serialization, toward the end of saving retries

## 0.0.1-beta.9

- Restores `ReadinessMixin` to original API which involves calling `markReady`
explicitly.

## 0.0.1-beta.8

- Renames `ReadinessMixin.status` to `ReadinessMixin.readiness` to reduce
  conflicts.

## 0.0.1-beta.7

- Adds web support.

## 0.0.1-beta.6

- Initial beta version.
