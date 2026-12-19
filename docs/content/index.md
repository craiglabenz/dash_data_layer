---
title: Data Layer
description: A pure Dart package for declarative data fetching, request-based caching, and offline retry orchestration.
---

<img src="/images/icon-name-horizontal.png" alt="data_layer" style="max-width: 340px; margin-bottom: 1rem;" />

<div style="display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 1.25rem;">
  <a href="https://pub.dev/packages/data_layer"><img src="https://img.shields.io/pub/v/data_layer.svg" alt="pub package" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer.yaml"><img src="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer.yaml/badge.svg" alt="CI" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer.yaml"><img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/craiglabenz/dash_data_layer/badges/data_layer_coverage.json" alt="coverage" style="margin: 0;" /></a>
</div>

**`data_layer`** is a pure Dart package for declarative data fetching, request-based caching, and offline-resilient write retries.

<Info>

Want to see multi-tier caching, TTL expiration, stale-while-offline reads, and durable retry queues in action? Open the interactive **[Live Explorer Demo](/demo/)** right in your browser.

</Info>

## Motivation

Correctly managing data is one of the most important parts of any app, and failure to separate it from state management plays a significant role in complicating a codebase.

Naive approaches—like always loading data from the server every time you need it—are easy, but neither performant nor offline-friendly. That suggests *caching* data; but since cache invalidation is one of the hardest problems in computer science, *there be dragons*.

`pkg:data_layer` gives you a simple, deterministic layer between your state management and your data backends.

## Features

- **Declarative repositories** handling fetching, read-through / write-through caching, and deterministic invalidation.
- **Two-layer request-based caching** so shared records are never duplicated across filtered or paginated queries.
- **TTL & stale-while-offline reads** (`allowExpired` + `getItemsAllowExpired`) with explicit staleness metadata (`isStale`).
- **Offline-first retries** with exponential backoff, connectivity awareness, and durable write persistence across app restarts.
- **Backend-agnostic sources**: built-in `LocalMemorySource`, `RestSource`, and `ProxySource`, plus first-party add-ons for Hive, Flutter connectivity, Cloud Firestore, and Firestore Admin.
- **Streaming & DTOs**: `WatchableSource` for real-time updates and `MessageRepository` for typed command DTOs.

## Quick Install

```yaml
dependencies:
  data_layer: ^0.0.10

  # Optional: durable on-device caching & write retry persistence across restarts
  data_layer_hive: ^0.0.5+2

  # Optional: Flutter connectivity awareness via connectivity_plus
  data_layer_flutter: ^0.0.3
```

## Explore the Ecosystem

| Package | Purpose | pub.dev |
| --- | --- | --- |
| [`data_layer`](/getting-started) | Core repositories, `SourceList`, caching, filters, pagination, retries | [![pub](https://img.shields.io/pub/v/data_layer.svg)](https://pub.dev/packages/data_layer) |
| [`data_layer_hive`](/packages/hive) | `HiveSource` cache + durable `HiveOperationsPersistence` | [![pub](https://img.shields.io/pub/v/data_layer_hive.svg)](https://pub.dev/packages/data_layer_hive) |
| [`data_layer_flutter`](/packages/flutter) | `ConnectivityPlusStream` for offline/reconnect detection | [![pub](https://img.shields.io/pub/v/data_layer_flutter.svg)](https://pub.dev/packages/data_layer_flutter) |
| [`data_layer_firestore`](/packages/firestore) | Flutter Cloud Firestore `WatchableSource` | [![pub](https://img.shields.io/pub/v/data_layer_firestore.svg)](https://pub.dev/packages/data_layer_firestore) |
| [`data_layer_firestore_admin`](/packages/firestore) | Server-side Dart Firestore Admin source | [![pub](https://img.shields.io/pub/v/data_layer_firestore_admin.svg)](https://pub.dev/packages/data_layer_firestore_admin) |

Next: jump into [Getting Started](/getting-started) or read the [Architecture](/architecture) overview.
