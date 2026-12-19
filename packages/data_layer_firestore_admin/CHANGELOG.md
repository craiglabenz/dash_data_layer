# Changelog

## 0.1.0

- Updated `data_layer` dependency to `^0.1.0`.

## 0.0.4+1

- Renames `skills/` directories and `SKILL.md` names to include the package prefix for `pkg:skills` (`skills get`) downloading.

## 0.0.4

- Honors `RequestDetails` pagination (page/offset, limit, and cursor) in `getItems`.

## 0.0.3

- Matches pkg:data_layer version 0.0.9 by renaming `delete` to `deleteItem` and by adding `deleteItems`

## 0.0.2

* Adds `raw` method to Firestore source for untyped merges.

## 0.0.1

- Initial release of `pkg:data_layer_firestore_admin` providing `FirestoreAdminSource` using `google_cloud_firestore`.
