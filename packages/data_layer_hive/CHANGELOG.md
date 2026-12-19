# Changelog

## 0.1.0

- **Breaking:** Updated `data_layer` dependency to `^0.1.0`.
- **Breaking:** Switched `HiveOperationsPersistence` to `Box<String>` JSON serialization for reliable nested map deserialization across app restarts, and replaced `getSavedOperations()` with `getOperations()`, `markComplete()`, and `clear()`.
- Added `ttl` and `now` parameters to the `HiveSource` constructor.
- Added real-Hive restart persistence tests and stale-while-offline fallback tests.

## 0.0.5+1

- Renames `skills/` directories and `SKILL.md` names to include the package prefix for `pkg:skills` (`skills get`) downloading.

## 0.0.5

- Matches pkg:data_layer version 0.0.9 by renaming `delete` to `deleteItem` and by adding `deleteItems`

## 0.0.4

- Improves handling of schema changes by wrapping all reads in a try-catch and evicting keys that fail to deserialize.

## 0.0.3

- Updates `sendMessage` return type from `T` to `T?`.

## 0.0.2-rc.1

- Adds HiveOperationPersistence to support long-lived storage of retries.

## 0.0.1-beta.7

- Bumps to latest data_layer version and calls `markReady`.

## 0.0.1-beta.6

- Adds web support.

## 0.0.1-beta.5

- Initial version.
