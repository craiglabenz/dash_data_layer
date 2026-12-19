---
title: Offline & Retries
description: Configure DefaultRetryPolicy, durable write persistence across app restarts, ConnectivityService, and retry observability.
---

# Offline & Retries

`pkg:data_layer` makes offline write queueing and exponential-backoff retries nearly zero-boilerplate: wire up a `RetryPolicy` and a `ConnectivityService` on your `SourceList`, and failed operations are automatically persisted, scheduled, and replayed.

## Configuring `DefaultRetryPolicy`

`DefaultRetryPolicy<T>` uses two `OperationPersistence<T>` stores:

- **`readsPersistence`**: Usually `InMemoryOperationPersistence<T>()`, since reads have no side effects and can simply be re-requested on the next launch.
- **`writesPersistence`**: Usually `HiveOperationsPersistence<T>` (from [`data_layer_hive`](/packages/hive)), which serializes failed writes to disk so they survive full app restarts and replay in strict chronological (`createdAt`) order once connectivity returns.

<Snippet name="retry_policy_setup" />

## Connectivity Awareness

`ConnectivityService` uses a Template Method design:

- Subclasses implement `Future<bool> get isConnected` and a **broadcast** `Stream<bool> get onConnectivityChanged`.
- The base class's concrete `listen()` automatically emits the initial `isConnected` state to new subscribers, deduplicates consecutive identical values, and ensures pending writes persisted across an app restart replay immediately if the app launches back online.

For Flutter apps, use `ConnectivityPlusStream` from [`data_layer_flutter`](/packages/flutter).

## Observing Retry Activity

`DefaultRetryPolicy<T>` exposes:

- **`pendingOperations`**: Unmodifiable snapshot of currently queued/scheduled operations (hydrated automatically on startup).
- **`events`**: A broadcast `Stream<RetryEvent<T>>` emitting typed Freezed events:
  - `RetryQueuedEvent` (with `operation` and `reason`)
  - `RetryReconnectingEvent` (with ordered `operations` being replayed)
  - `RetryTriggeredEvent` (when a backoff timer fires)
  - `RetryCompletedEvent` (when a retried operation succeeds)
  - `RetryClearedEvent` (when the queue is manually cleared)

<Snippet name="retry_events_listener" />

## Opting Out Per Request

Set `shouldRetry: false` on `RequestDetails` for one-off operations that should fail immediately without queueing:

<Snippet name="retry_opt_out" />
