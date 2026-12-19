---
title: Loading & Writing Data
description: Read, write, and delete records with Repository methods, RequestDetails, and RequestType.
---

# Loading & Writing Data

## Reading Data

`Repository<T>` exposes three core read methods (`getByIds` returns a `(List<T> items, Set<String> missingIds)` record so callers can see any unfulfilled IDs):

<Snippet name="loading_basic" />

When you want to allow stale/expired cached data as an offline fallback *and* know whether the returned data is stale, use the `*AllowExpired` sibling methods—see [Caching, TTL & Stale Data](/guides/caching-and-ttl).

## `RequestType`

Every read is governed by `RequestDetails.requestType`:

| `RequestType` | Behavior |
| --- | --- |
| `.global` *(default)* | Checks local sources first; falls back to remote sources on a miss and caches the result locally. |
| `.refresh` | Skips local sources, fetches fresh data from remote sources, and overwrites the local cache for that request. |
| `.local` | Only checks local sources for an exact `cacheKey` hit. Never hits the network. |
| `.allLocal` | Returns all records currently stored in local sources regardless of request-based cache keys. Never hits the network. |

<Info>

**`.local` vs `.allLocal`:** `.local` is **request-based**—it only returns records cached for that exact `RequestDetails` (`filter` + `pagination`). `.allLocal` opts out of request-based caching and returns every record currently stored on-device (optionally filtered with a [`LocalFilter<T>`](/guides/filtering-and-pagination#opt-in-local-filtering-with-localfiltert)).

</Info>

## Writing & Deleting Data

<Snippet name="writing_and_deleting" />

## Updating `RequestDetails` with `copyWith`

`RequestDetails` provides a full `copyWith` method (including explicit `null` clearing for nullable fields like `filter`, `pagination`, `ttl`, and `allowExpired`):

<Snippet name="request_details_copy_with" />
