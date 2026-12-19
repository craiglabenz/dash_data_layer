## 0.1.0

- **Breaking:** Updated `data_layer` dependency to `^0.1.0` and migrated `ConnectivityPlusStream` to the `ConnectivityService` Template Method (`onConnectivityChanged` broadcast stream).

## 0.0.2+1

- Renames `skills/` directories and `SKILL.md` names to include the package prefix for `pkg:skills` (`skills get`) downloading.

## 0.0.2

- Initial version
- Introduces `ConnectivityPlusStream`, a `pkg:connectivity_plus`-powered `ConnectivityService` for use with `SourceList` objects that should smartly handle retries when a device is offline.
