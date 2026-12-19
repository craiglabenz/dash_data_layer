<p align="center">
  <img src="https://raw.githubusercontent.com/craiglabenz/dash_data_layer/main/assets/icon-name-horizontal.png" alt="data_layer" width="380" />
</p>

<p align="center">
  <a href="https://pub.dev/packages/data_layer"><img src="https://img.shields.io/pub/v/data_layer.svg" alt="pub package" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer.yaml"><img src="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer.yaml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer.yaml"><img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/craiglabenz/dash_data_layer/badges/data_layer_coverage.json" alt="coverage" /></a>
</p>

A pure Dart package for declarative data fetching, request-based caching, and offline-resilient write retries.

- **Documentation:** [dashdatalayer.dev](https://dashdatalayer.dev)
- **Interactive Demo:** [dashdatalayer.dev/demo](https://dashdatalayer.dev/demo/)

## Motivation

Correctly managing data is one of the most important parts of any app, and failure to separate it from state management plays a significant role in complicating one's codebase.

Further, naive approaches like always loading data from the server every time you need it are easy, but not performant or offline-friendly. This suggests *caching* data; but as cache invalidation is one of the three hard problems in computer science, *there be dragons*.

`pkg:data_layer` aims to provide a simple, yet powerful, way to manage data in your app.

## Documentation & Ecosystem

Visit **[dashdatalayer.dev](https://dashdatalayer.dev)** for full guides, architecture deep dives, and API walkthroughs, or try caching, TTL expiration, and offline retries live in the **[Interactive Explorer](https://dashdatalayer.dev/demo/)**.

| Package | Docs | pub.dev |
| --- | --- | --- |
| `data_layer` | [Getting Started](https://dashdatalayer.dev/getting-started) | [![pub](https://img.shields.io/pub/v/data_layer.svg)](https://pub.dev/packages/data_layer) |
| `data_layer_hive` | [Hive Guide](https://dashdatalayer.dev/packages/hive) | [![pub](https://img.shields.io/pub/v/data_layer_hive.svg)](https://pub.dev/packages/data_layer_hive) |
| `data_layer_flutter` | [Flutter Guide](https://dashdatalayer.dev/packages/flutter) | [![pub](https://img.shields.io/pub/v/data_layer_flutter.svg)](https://pub.dev/packages/data_layer_flutter) |
| `data_layer_firestore` | [Firestore Guide](https://dashdatalayer.dev/packages/firestore) | [![pub](https://img.shields.io/pub/v/data_layer_firestore.svg)](https://pub.dev/packages/data_layer_firestore) |
| `data_layer_firestore_admin` | [Firestore Admin Guide](https://dashdatalayer.dev/packages/firestore) | [![pub](https://img.shields.io/pub/v/data_layer_firestore_admin.svg)](https://pub.dev/packages/data_layer_firestore_admin) |
