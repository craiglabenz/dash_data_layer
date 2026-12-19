---
title: Firestore & Firestore Admin
description: Cloud Firestore sources for Flutter (data_layer_firestore) and server-side Dart (data_layer_firestore_admin).
---

# Firestore & Firestore Admin

Two first-party packages connect `data_layer` to Cloud Firestore—one for Flutter client apps and one for server-side Dart backends.

## `data_layer_firestore` (Flutter)

<div style="display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 1.25rem;">
  <a href="https://pub.dev/packages/data_layer_firestore"><img src="https://img.shields.io/pub/v/data_layer_firestore.svg" alt="pub package" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_firestore.yaml"><img src="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_firestore.yaml/badge.svg" alt="CI" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_firestore.yaml"><img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/craiglabenz/dash_data_layer/badges/data_layer_firestore_coverage.json" alt="coverage" style="margin: 0;" /></a>
</div>

Implements `WatchableSource<T>` on top of `cloud_firestore` with real-time streaming, automatic `Timestamp` ↔ ISO-8601 conversion, server timestamp fields, and untyped `.raw()` merges:

<Snippet name="firestore_source_setup" />

## `data_layer_firestore_admin` (Server-Side Dart)

<div style="display: flex; flex-wrap: wrap; gap: 8px; align-items: center; margin-bottom: 1.25rem;">
  <a href="https://pub.dev/packages/data_layer_firestore_admin"><img src="https://img.shields.io/pub/v/data_layer_firestore_admin.svg" alt="pub package" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_firestore_admin.yaml"><img src="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_firestore_admin.yaml/badge.svg" alt="CI" style="margin: 0;" /></a>
  <a href="https://github.com/craiglabenz/dash_data_layer/actions/workflows/data_layer_firestore_admin.yaml"><img src="https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/craiglabenz/dash_data_layer/badges/data_layer_firestore_admin_coverage.json" alt="coverage" style="margin: 0;" /></a>
</div>

Provides server-side Firestore bindings using `pkg:google_cloud_firestore`:

<Snippet name="firestore_admin_source_setup" />
