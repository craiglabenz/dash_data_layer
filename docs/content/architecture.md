---
title: Architecture
description: Understand DataContract, SourceOperationType, Repository, and how SourceList orchestrates local and remote sources.
---

# Architecture

Everything in `pkg:data_layer` revolves around satisfying the **`DataContract`** interface across three clean layers: **Repository**, **SourceList**, and **Sources**.

## The `DataContract` Interface

Primary CRUD methods:

- `getById` — Retrieves a single item by its ID (no filters or pagination).
- `getByIds` — Retrieves a `(List<T> items, Set<String> missingIds)` record for a `Set<String>` of IDs (no filters or pagination).
- `getItems` — Retrieves a list of items, optionally filtered and/or paginated.
- `setItem` — Persists a single item.
- `setItems` — Persists a list of items.
- `deleteItem` — Deletes a single item by ID (returns `Future<bool>` on `Repository`).
- `deleteItems` — Deletes multiple items matching a request (returns `Future<bool>` on `Repository`).

Streaming equivalents (on `WatchableSource` / `WatchableRepository`):

- `watch` — Streams updates to a single item by ID.
- `watchByIds` — Streams `(List<T> items, Set<String> missingIds)` updates for a set of IDs.
- `watchList` — Streams updates to items satisfying a request.

Command / DTO writes (on `MessageRepository`):

- `sendMessage` — Sends a separate DTO type while returning the primary model type `T`.

## Capability Declarations (`supportedOperations`)

Each `Source` declares which operations it supports via `supportedOperations` (`Set<SourceOperationType>`). `SourceList` automatically checks `source.supports(operation.type)` and skips any source that doesn't support the requested operation—making read-only sources, write-only audit sinks, or partial endpoints first-class citizens without throwing unexpected errors.

## Understanding the `SourceList`

`SourceList<T>` is the heart of `pkg:data_layer`. You should never need to subclass `SourceList`; all custom behavior belongs in your `Repository` or `Source` implementations.

`SourceList` juggles data between an ordered list of `Source` objects, each marked as either `SourceType.local` or `SourceType.remote`:

<Snippet name="source_list_basic" />

### Ordering Local Sources

Always place **faster, more immediate** sources first.

<Warning>

Avoid stacking a durable local source (like `HiveSource`) *before* an in-memory source (`LocalMemorySource`). If `HiveSource` is first, it will satisfy reads before `LocalMemorySource` is ever consulted, turning the in-memory cache into pure overhead. In most apps, a **single** local source (like `HiveSource`) is all you need.

</Warning>

### Read-Through & Write-Through Flow

1. **First read (`getItems()`):** `SourceList` queries local sources first. On a cache miss, it queries remote sources, writes the returned records back into every local source under that request's cache key, and returns the items.
2. **Repeat read (`getItems()`):** Matches the local request cache and returns immediately without hitting the network.
3. **Different query (`getItems(details: RequestDetails(filter: ActiveUsersFilter()))`):** Produces a different `cacheKey`, so it misses the local request cache and queries the remote source.
4. **Write (`setItem(User(name: 'Ada'))`):** Detects the missing ID, writes to the remote source for server ID generation (e.g., `'abc'`), caches the returned record locally by ID, and returns it.
5. **Subsequent `getById('abc')`:** Immediate local cache hit!
6. **Refreshing list caches:** Local sources cannot guess which filtered server queries should include a newly created record, so use `RequestType.refresh` when you want to re-sync a list query with the server, or `RequestType.allLocal` when you want everything currently stored locally.
