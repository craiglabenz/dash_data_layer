import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:example/models/video_game.dart';

/// Tracks when an item was cached and when its TTL expires for UI visualization.
class CacheTtlEntry {
  const CacheTtlEntry({
    required this.cachedAt,
    required this.ttl,
    DateTime? expiresAt,
  }) : _explicitExpiresAt = expiresAt;

  /// Reconstructs a [CacheTtlEntry] from a persisted [expiresAt] timestamp
  /// stored in Hive's `*_items_expiry` box.
  factory CacheTtlEntry.fromPersistedExpiry({
    required DateTime expiresAt,
    Duration? defaultTtl,
  }) {
    final effectiveTtl = defaultTtl ?? const Duration(minutes: 5);
    return CacheTtlEntry(
      cachedAt: expiresAt.subtract(effectiveTtl),
      ttl: effectiveTtl,
      expiresAt: expiresAt,
    );
  }

  final DateTime cachedAt;
  final Duration? ttl;
  final DateTime? _explicitExpiresAt;

  DateTime? get expiresAt =>
      _explicitExpiresAt ?? (ttl == null ? null : cachedAt.add(ttl!));

  Duration? remainingAt(DateTime now) {
    final exp = expiresAt;
    if (exp == null) return null;
    final diff = exp.difference(now);
    return diff.isNegative ? Duration.zero : diff;
  }

  bool isExpiredAt(DateTime now) {
    final exp = expiresAt;
    return exp != null && now.isAfter(exp);
  }

  /// Fraction of TTL remaining in `[0.0, 1.0]`, or `null` if no TTL.
  double? progressAt(DateTime now) {
    final total = ttl;
    final rem = remainingAt(now);
    if (total == null || rem == null || total.inMilliseconds <= 0) return null;
    return (rem.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
  }
}

/// Adds lowercase title `contains` search and TTL metadata tracking to any
/// [LocalSource<VideoGame>].
mixin TitleSearchableSource on LocalSource<VideoGame> {
  final _ttlEntries = <String, CacheTtlEntry>{};

  Map<String, CacheTtlEntry> get ttlEntries => Map.unmodifiable(_ttlEntries);

  void _recordTtl(String id, Duration? operationTtl) {
    final effectiveTtl = operationTtl ?? ttl;
    _ttlEntries[id] = CacheTtlEntry(
      cachedAt: DateTime.now(),
      ttl: effectiveTtl,
    );
  }

  /// Performs a lowercase string `contains` search over all [VideoGame]s
  /// currently stored in this source.
  Future<List<VideoGame>> searchByTitle(String query) async {
    final normalized = query.trim().toLowerCase();
    final result = await super.getItems(
      ReadListOperation<VideoGame>(
        operationId: 'search-title-${DateTime.now().microsecondsSinceEpoch}',
        details: RequestDetails(requestType: .allLocal, allowExpired: true),
        createdAt: DateTime.now().toUtc(),
      ),
    );
    if (result case ReadListSuccess<VideoGame>(:final items)) {
      final filtered = normalized.isEmpty
          ? items.toList()
          : items
                .where((g) => g.title.toLowerCase().contains(normalized))
                .toList();
      filtered.sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
      return filtered;
    }
    return const [];
  }

  @override
  Future<ReadListResult<VideoGame>> getItems(
    ReadListOperation<VideoGame> operation,
  ) async {
    final result = await super.getItems(operation);
    // Support filtering locally when RequestType.allLocal is used with a
    // GameFilter (including lowercase title contains).
    if (operation.details.requestType == RequestType.allLocal &&
        operation.details.filter is GameFilter &&
        result is ReadListSuccess<VideoGame>) {
      final filter = operation.details.filter! as GameFilter;
      final matched = result.items.where(filter.matches).toList();
      return ReadListResult<VideoGame>.fromList(
        matched,
        operation.details,
        result.missingItemIds,
        bindings.getId,
        isStale: result.isStale,
      );
    }
    return result;
  }

  @override
  Future<WriteResult<VideoGame>> setItem(
    WriteOperation<VideoGame> operation,
  ) async {
    final result = await super.setItem(operation);
    if (result is WriteSuccess<VideoGame> && result.item.id != null) {
      _recordTtl(result.item.id!, operation.details.ttl);
    }
    return result;
  }

  @override
  Future<WriteListResult<VideoGame>> setItems(
    WriteListOperation<VideoGame> operation,
  ) async {
    final result = await super.setItems(operation);
    if (result is WriteListSuccess<VideoGame>) {
      for (final item in result.items) {
        if (item.id != null) {
          _recordTtl(item.id!, operation.details.ttl);
        }
      }
    }
    return result;
  }

  @override
  Future<DeleteResult<VideoGame>> deleteItem(
    DeleteOperation<VideoGame> operation,
  ) async {
    final result = await super.deleteItem(operation);
    if (result is DeleteSuccess<VideoGame>) {
      _ttlEntries.remove(operation.itemId);
    }
    return result;
  }

  @override
  Future<void> clear() async {
    _ttlEntries.clear();
    await super.clear();
  }
}

class SearchableMemorySource extends LocalMemorySource<VideoGame>
    with TitleSearchableSource {
  SearchableMemorySource({
    required super.bindings,
    super.now,
    super.ttl,
  });
}

class SearchableHiveSource extends LocalSource<VideoGame>
    with TitleSearchableSource {
  factory SearchableHiveSource({
    required Bindings<VideoGame> bindings,
    required Future<void> hiveInit,
    required String boxName,
    Duration? ttl,
  }) {
    final itemsExpiryCache = HiveCache<DateTime>(
      '${boxName}_items_expiry',
      hiveInit,
    );
    return SearchableHiveSource.withCustomExpiry(
      bindings: bindings,
      hiveInit: hiveInit,
      boxName: boxName,
      itemsExpiryCache: itemsExpiryCache,
      ttl: ttl,
    );
  }

  SearchableHiveSource.withCustomExpiry({
    required super.bindings,
    required Future<void> hiveInit,
    required String boxName,
    required HiveCache<DateTime> itemsExpiryCache,
    super.ttl,
  }) : _itemsExpiryCache = itemsExpiryCache,
       super(
         itemsCache: ExpiringCache<VideoGame>(
           cache: HiveCache<VideoGame>(boxName, hiveInit),
           cacheExpiryTimes: itemsExpiryCache,
         ),
         requestCache: ExpiringCache<Set<String>>(
           cache: HiveCache<Set<String>>('${boxName}_requests', hiveInit),
           cacheExpiryTimes: HiveCache<DateTime>(
             '${boxName}_requests_expiry',
             hiveInit,
           ),
         ),
         paginatedRequestCache: HiveCache<Set<String>>(
           '${boxName}_paginated_requests',
           hiveInit,
         ),
       );

  final HiveCache<DateTime> _itemsExpiryCache;

  /// Hydrates [_ttlEntries] from Hive's persisted `*_items_expiry` box so L2
  /// Hive displays accurate live TTL countdowns even after a page reload.
  Future<void> syncPersistedExpiries(Iterable<String> presentItemIds) async {
    final persisted = await _itemsExpiryCache.readAll();
    final now = DateTime.now();
    for (final id in presentItemIds) {
      if (_ttlEntries.containsKey(id)) continue;
      final expiresAt = persisted[id];
      if (expiresAt != null) {
        _ttlEntries[id] = CacheTtlEntry.fromPersistedExpiry(
          expiresAt: expiresAt.toLocal(),
          defaultTtl: ttl,
        );
      } else {
        _ttlEntries[id] = CacheTtlEntry(cachedAt: now, ttl: null);
      }
    }
  }
}
