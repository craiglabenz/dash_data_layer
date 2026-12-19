---
title: Local Sources
description: Use LocalMemorySource or build custom persistent LocalSources with SourceCache and LocalSource.builders.
---

# Local Sources

A `LocalSource<T>` stores cached records on-device. Internally, `LocalSource` splits persistence into three distinct caches:

1. **`itemsCache`**: Stores the actual records keyed by ID (wrapped in `ExpiringCache<T>` for automatic TTL support).
2. **`requestCache`**: Maps deterministic request `cacheKey`s to `Set<String>` of record IDs (also wrapped in `ExpiringCache<Set<String>>`).
3. **`paginatedRequestCache`**: Tracks paginated request keys for clean cache invalidation.

Because `ExpiringCache` handles TTL expiration centrally, custom local persistence engines never need to re-implement TTL logic.

## Built-In `LocalMemorySource`

For fast in-memory caching that lasts for the current session:

<Snippet name="local_memory_source" />

For durable on-device persistence across app restarts, see [`HiveSource`](/packages/hive).

## Building a Custom Persistent `LocalSource`

To integrate another local database (such as SQLite, Drift, or SharedPreferences), implement `SourceCache<T>` for your storage engine and wire it up via `LocalSource.builders`:

<Snippet name="local_source_builders" />
