---
title: data_layer_hive
description: Durable local caching with HiveSource and crash-safe write retry queues with HiveOperationsPersistence.
---

# `data_layer_hive`

<div style="display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 1.25rem;">
  <a href="https://pub.dev/packages/data_layer_hive"><img src="https://img.shields.io/pub/v/data_layer_hive.svg" alt="pub package" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_hive.yaml"><img src="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_hive.yaml/badge.svg" alt="CI" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_hive.yaml"><img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/craiglabenz/dash_data_layer/badges/data_layer_hive_coverage.json" alt="coverage" style="margin: 0;" /></a>
</div>

`data_layer_hive` brings durable, offline-friendly document caching (`HiveSource`) and restart-resilient retry persistence (`HiveOperationsPersistence`) powered by `pkg:hive_ce`.

## Installation

```yaml
dependencies:
  data_layer: ^0.0.10
  data_layer_hive: ^0.0.5+2
  hive_ce: ^2.15.1
```

## Using `HiveSource`

`HiveSource<T>` implements `LocalSource<T>` with optional default `ttl` support:

<Snippet name="hive_source_setup" />

## Durable Write Retries (`HiveOperationsPersistence`)

Pass `HiveOperationsPersistence<T>` as `writesPersistence` on `DefaultRetryPolicy` so failed writes survive full app restarts and replay in chronological order when connectivity returns:

<Snippet name="hive_retry_persistence" />
