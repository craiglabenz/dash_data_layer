---
title: Caching, TTL & Stale Data
description: How request-based caching, disappearing-data cleanup, TTL expiry, and stale-while-offline reads work.
---

# Caching, TTL & Stale Data

## Two-Layer Request-Based Caching

`pkg:data_layer` caches remote responses automatically using a two-layer strategy:

1. **Request cache (`Map<CacheKey, Set<String>>`):** Maps a deterministic `md5` hash of a request's `filter` and `pagination` to the IDs of the records returned for that request.
2. **Item cache (`Map<String, T>`):** Maps each record ID to the actual payload.

Because two overlapping queries only store **ID pointers** in the request cache, shared records are never duplicated on disk or in memory. And because `cacheKey` uses deterministic `md5` hashing instead of Dart's runtime `hashCode`, cache keys survive app restarts.

## Forcing Cache Misses (`.refresh`)

Use `RequestType.refresh` whenever you want to bypass local sources and re-fetch fresh data from the backend:

<Snippet name="caching_refresh" />

### Disappearing Data Cleanup

When a `.refresh` query returns fewer records than it previously did (for example, `User1` was removed or no longer matches `MyFilter()`), `SourceList` updates that request's ID mapping to only contain the new results. If `User1` is no longer referenced by *any* cached request, it is also pruned from the local item cache automatically.

## Expiring Cached Data (TTL)

By default, cached entries never expire. **TTL (Time To Live) is strictly a write-side value**—it controls how long an entry remains retrievable once written to a `LocalSource`. Reads cannot set or tighten a TTL; if a read requires fresher data than what is cached, use `RequestType.refresh` instead.

You can configure a `ttl` at two levels:

1. **Source-level default TTL:** Pass `ttl: const Duration(minutes: 5)` to `LocalMemorySource` or `HiveSource` so every write (including remote read-through cache fills) expires after that duration.
2. **Per-write override:** Pass `ttl:` on `RequestDetails.write(ttl: ...)` to override the source default for that specific write.

<Snippet name="caching_ttl" />

When an entry's TTL elapses, standard reads treat it as a cache miss and fetch fresh data from the remote source.

## Stale-While-Offline Reads (`allowExpired`)

If a user opens your app offline (or a remote call fails) after cached items have expired, you can opt into returning expired local entries instead of showing an empty screen—while still knowing whether the data is stale!

Use the dedicated `*AllowExpired` methods on `Repository`, which return a record containing `isStale` (and `missingIds` for `getByIdsAllowExpired`):

<Snippet name="caching_allow_expired" />

<Info>

When the device is **online**, `getItemsAllowExpired` still attempts a fresh remote fetch first—it only falls back to expired local entries if the device is offline, the remote call fails, or `requestType` is `.local` / `.allLocal`.

</Info>

You can also enable stale fallback globally on a `SourceList` via `allowExpiredByDefault: true` (and disable it on sensitive requests with `RequestDetails.read(allowExpired: false)`). In debug mode, calling standard `getById` / `getByIds` / `getItems` when `allowExpired` is active triggers an assertion reminding you to use the `*AllowExpired` sibling so `isStale` is never silently dropped.

## Clearing Caches

<Snippet name="caching_clear" />
