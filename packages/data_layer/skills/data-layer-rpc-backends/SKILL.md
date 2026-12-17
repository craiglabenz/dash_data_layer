---
name: data-layer-rpc-backends
description: Explains how to model type-safe RPC backends like Serverpod with ProxySource and standard Repository CRUD methods instead of custom RPC-style repository methods.
metadata:
  last_modified: Wed, 16 Dec 2026 15:35:00 GMT

---

# Modeling RPC Backends (Serverpod, gRPC, etc.)

Sufficiently consistent REST APIs can be automated by a single `RestSource` across all models. By contrast, end-to-end type-safe RPC backends—such as **Serverpod** or **gRPC**—cannot be served by a single generic remote source because each data type has its own concrete client methods for reading and writing data.

When integrating an RPC backend with `pkg:data_layer`:

1. **Use a `ProxySource<T>` per model** rather than trying to build one universal `ServerpodSource`. See the `data-layer-authoring-proxy-source` skill for the full details on constructing and wiring `ProxySource` handlers.
2. **Pair it with a local source (e.g., `LocalMemorySource<T>`)** in your `SourceList<T>`. The value of `pkg:data_layer` with an RPC backend is not simplifying the RPC call itself—it is getting automatic, deterministic caching, request deduplication, and retry logic across all of your sources.
3. **Use standard `Repository` CRUD methods (`setItem`, `getById`, `getItems`, `deleteItem`)** instead of adding custom RPC-style methods onto your `Repository`.

## Avoid Custom RPC-Style Repository Methods

When an RPC backend exposes an action-oriented endpoint (or when you want to toggle or update a single field), **do not** add custom action methods to your `Repository` subclass:

```dart
// BAD: Do not add bespoke RPC-style methods to Repository.
class TodoRepository extends Repository<Todo> {
  ...

  Future<void> toggleCompleted(String id) async {
    await serverpodClient.todo.toggleCompleted(id);
  }
}
```

Adding `toggleSomeField(...)`, `archiveItem(...)`, or similar methods onto a `Repository` bypasses `SourceList`, which breaks:
- Local cache updates (`LocalMemorySource` / Hive / etc. become stale)
- Retry and offline queuing policies
- Consistent read/write orchestration across sources

## Use `setItem()` With the Updated Object Instead

Instead, update the field on the model in your application/state layer and pass the updated object to `setItem()`:

```dart
// GOOD: Update the model and call setItem().
final updated = todo.copyWith(completed: !todo.completed);
await todoRepository.setItem(updated);
```

Your `ProxySource<T>` then translates `setItemHandler` (`WriteOperation<T>`) into the concrete RPC call:

```dart
class TodoRepository extends Repository<Todo> {
  TodoRepository(Client serverpodClient)
      : super(
          SourceList<Todo>(
            bindings: Todo.bindings,
            sources: [
              LocalMemorySource<Todo>(bindings: Todo.bindings),
              ProxySource<Todo>(
                sourceType: SourceType.remote,
                bindings: Todo.bindings,
                getByIdHandler: (ReadOperation<Todo> op) async {
                  return await serverpodClient.todo.getById(op.itemId);
                },
                setItemHandler: (WriteOperation<Todo> op) async {
                  return await serverpodClient.todo.save(op.item);
                },
              ),
            ],
          ),
        );
}
```

Because `setItem()` flows through `SourceList`, every configured local cache, TTL policy, and retry mechanism stays in sync automatically. For more on wiring `ProxySource` handlers, refer to `data-layer-authoring-proxy-source`.

## Alternative: `MessageRepository` With Action Messages

An alternate and equally valid approach—especially when your RPC backend exposes distinct action endpoints rather than a single `save` method—is to pair your `ProxySource<T>` with a `MessageRepository<T, M>` and tie each backend method to a dedicated message variant (for example, a `freezed` sealed union).

Instead of adding custom methods to `Repository`, you dispatch `repository.sendMessage(MyMessage.toggleCompleted(), targetId: todo.id)` and handle each message variant in `ProxySource.sendMessageHandler`. Because `sendMessage` flows through `SourceList`, caching and retry behavior remain intact. See `data-layer-dtos-and-message-repository` for how to structure `MessageRepository` and wire `sendMessageHandler` to RPC methods.

