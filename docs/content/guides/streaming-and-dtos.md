---
title: Streaming & DTOs
description: Stream live updates with WatchableSource and send typed command DTOs with MessageRepository.
---

# Streaming & DTOs

## Streaming Data (`WatchableSource`)

When your backend supports real-time updates (Cloud Firestore, Supabase Realtime, Serverpod WebSockets, etc.), implement `WatchableSource<T>` alongside its three streaming methods:

- `watch(WatchOperation<T> op)` — Streams updates to a single item by ID.
- `watchByIds(WatchByIdsOperation<T> op)` — Streams updates to a set of items by IDs.
- `watchList(WatchListOperation<T> op)` — Streams updates to a filtered/paginated collection.

See [`data_layer_firestore`](/packages/firestore) for a ready-to-use `WatchableSource` backed by Cloud Firestore.

## Typed Command DTOs (`MessageRepository`)

Sometimes the payload you send to create or update a record has a different shape from the full persisted model returned by the server (for example, omitting server-assigned `id` or `createdAt` fields).

Use `MessageRepository<T, M>` (a subclass of `Repository<T>`) with a sealed DTO union (written by hand or generated with `pkg:freezed`):

<Snippet name="dto_sealed_union" />

Instantiate `MessageRepository` with `messageBindings` and send typed commands via `sendMessage`:

<Snippet name="message_repository_usage" />
