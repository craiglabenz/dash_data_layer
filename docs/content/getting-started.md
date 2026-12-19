---
title: Getting Started
description: Install data_layer, define Bindings, and wire up your first Repository and SourceList.
---

# Getting Started

## Installation

Add `data_layer` (and any optional companion packages) to your `pubspec.yaml`:

```yaml
dependencies:
  data_layer: ^0.0.10

  # Optional: persist caches and queued writes across restarts using Hive
  data_layer_hive: ^0.0.5+2

  # Optional: wire Flutter connectivity into retry policies
  data_layer_flutter: ^0.0.3
```

## Data Layer Principles

Before writing your first repository, keep two architectural rules in mind:

### 1. Data layer objects should usually be singletons

A `Repository` that loads and caches `User` objects should typically live for the entire lifecycle of your application and never be duplicated. Blocs, Cubits, Notifiers, or Providers come and go with screens, whereas a single `Repository` powers many screens and maintains shared caches.

### 2. Each repository should completely own its data type

Once you create a `UserRepository`, make it the single path for loading and saving `User` records across your app.

- If you have two distinct shapes of a model (e.g., a lightweight `ListPost` and a heavy `DetailPost`), create two repositories (`ListPostRepository` and `DetailPostRepository`) with their own `SourceList`s.
- Do **not** create multiple `UserRepository` instances just because different screens filter or paginate users differently—lean on `SourceList`'s request-based caching instead.

## Step 1: Define `Bindings`

`Bindings<T>` tells `data_layer` how to serialize/deserialize your model and extract its unique ID:

<Snippet name="bindings_basic" />

If your model supports local ID generation (for offline creation or local-only sources), use `CreationBindings<T>`:

<Snippet name="bindings_creation" />

## Step 2: Subclass `Repository`

`Repository<T>` is the clean public facade your application code interacts with. It provides default implementations for `getById`, `getByIds`, `getItems`, `getByIdAllowExpired`, `getByIdsAllowExpired`, `getItemsAllowExpired`, `setItem`, `setItems`, `deleteItem`, and `deleteItems`.

<Snippet name="repository_subclass" />

You can override methods to add domain-specific behavior, or leave them delegating straight to `SourceList`.

## Step 3: Instantiate with a `SourceList`

Wire up your repository by passing a `SourceList<T>` with your **most local, most immediate sources first**:

<Snippet name="repository_instantiate" />

To enable automatic retries and offline queueing, also pass a `RetryPolicy` and `ConnectivityService`:

<Snippet name="repository_with_retries" />

When shutting down a repository (for example, in tests or on user sign-out), call `await userRepository.close()` to cleanly dispose the underlying `SourceList`, `RetryPolicy`, and connectivity listeners.
