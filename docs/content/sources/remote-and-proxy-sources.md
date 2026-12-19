---
title: Remote & Proxy Sources
description: Connect REST backends with RestSource, subclass Source for custom APIs, or use ProxySource for RPC backends like Serverpod.
---

# Remote & Proxy Sources

## REST Backends (`RestSource` / `RestApi`)

For standard RESTful APIs, configure a shared `RestApi` client and pass it to `RestSource<T>`:

<Snippet name="rest_source_setup" />

## Subclassing `Source<T>`

If your backend uses non-standard envelopes, GraphQL, or custom batching, subclass `Source<T>` directly:

<Snippet name="custom_remote_source" />

## RPC Backends with `ProxySource` (e.g., Serverpod)

Strongly typed RPC frameworks like **Serverpod** don't map cleanly to a generic URL-based `RestSource`. Use `ProxySource<T>` to wrap typed endpoint calls while still getting automatic `SourceList` caching, TTL, and retry orchestration:

<Snippet name="proxy_source_serverpod" />
