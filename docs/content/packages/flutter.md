---
title: data_layer_flutter
description: Flutter connectivity integration for data_layer retry policies via ConnectivityPlusStream.
---

# `data_layer_flutter`

<div style="display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 1.25rem;">
  <a href="https://pub.dev/packages/data_layer_flutter"><img src="https://img.shields.io/pub/v/data_layer_flutter.svg" alt="pub package" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_flutter.yaml"><img src="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_flutter.yaml/badge.svg" alt="CI" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_flutter.yaml"><img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/craiglabenz/dash_data_layer/badges/data_layer_flutter_coverage.json" alt="coverage" style="margin: 0;" /></a>
</div>

`data_layer_flutter` provides Flutter-specific implementations of `data_layer` interfaces—starting with `ConnectivityPlusStream`, a `ConnectivityService` backed by `pkg:connectivity_plus`.

## Installation

```yaml
dependencies:
  connectivity_plus: ^6.1.0
  data_layer: ^0.0.10
  data_layer_flutter: ^0.0.3
```

## Wiring Connectivity into `SourceList`

<Snippet name="flutter_connectivity_setup" />

When the device goes offline, `SourceList` queues failed writes automatically and replays them in order the moment connectivity is restored (including across app restarts when paired with [`HiveOperationsPersistence`](/packages/hive)).
