---
title: Filtering & Pagination
description: Define deterministic Filters, understand LocalFilter on .allLocal, and use page or cursor Pagination.
---

# Filtering & Pagination

## Defining a `Filter`

Subclass `Filter` and provide a **deterministic `cacheKey`** (never use Dart's default `hashCode` or `Object.hash`, which change across runs) along with `toJson()` and `toParams()`:

<Snippet name="filter_definition" />

Pass the filter inside `RequestDetails`:

<Snippet name="filter_usage" />

## Why Filters Are Never Evaluated Locally on `.global` or `.local`

For request-based reads (`RequestType.global`, `RequestType.local`, and `RequestType.refresh`), local sources **never run filter predicates in memory**.

Why? Suppose you just created a single active user with `setItem(User(isActive: true))`, and then another screen asks for `getItems(details: RequestDetails(filter: ActiveUsersFilter()))`. If the local source evaluated `ActiveUsersFilter` in memory, it would return that 1 user as a "cache hit"—hiding hundreds of other active users on the server. Request-based caching guarantees you either get the complete server-blessed result for that exact query, or a cache miss that goes to the server.

## Opt-In Local Filtering with `LocalFilter<T>`

The one intentional exception is **`RequestType.allLocal`**. Because `.allLocal` explicitly opts out of request-based caching (*"give me whatever is currently cached on-device"*), you can declaratively filter those locally cached records by implementing `LocalFilter<T>`:

<Snippet name="local_filter_definition" />

<Snippet name="local_filter_all_local" />

<Warning>

Passing a plain `Filter` (one that does **not** implement `LocalFilter<T>`) alongside `RequestType.allLocal` triggers a debug `AssertionError` so server-only filters are never silently ignored.

</Warning>

## Pagination

Pagination works hand-in-hand with filtering and participates in the request's `cacheKey`:

<Snippet name="pagination_usage" />

Remote sources (like `RestSource`) serialize `Pagination` via `toParams()` / `toJson()` into query parameters for your backend.
