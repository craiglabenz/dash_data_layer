import 'package:data_layer/data_layer.dart'
    show Pagination, RequestDetails, RequestType;
import 'package:test/test.dart';

import '../models/test_model.dart';

void main() {
  final details = RequestDetails();
  final localDetails = RequestDetails(requestType: .local);
  final paginationDetails = RequestDetails(
    pagination: Pagination.page(1),
  );
  final page2Details = RequestDetails(
    pagination: Pagination.page(2),
  );
  final paginationDetailsWithFilter = RequestDetails(
    pagination: Pagination.page(1),
    filter: const MsgStartsWithFilter('abc'),
  );
  final page2DetailsWithFilter = RequestDetails(
    pagination: Pagination.page(2),
    filter: const MsgStartsWithFilter('abc'),
  );
  final localPaginationDetails = RequestDetails(
    requestType: .local,
    pagination: Pagination.page(1),
  );

  final localPaginationDetailsWithFilter = RequestDetails(
    requestType: .local,
    pagination: Pagination.page(1),
    filter: const MsgStartsWithFilter('abc'),
  );

  final localPage2Details = RequestDetails(
    requestType: .local,
    pagination: Pagination.page(2),
  );

  test('RequestTypes share cache keys despite different types', () {
    expect(details.cacheKey, equals(localDetails.cacheKey));
    expect(
      paginationDetailsWithFilter.cacheKey,
      equals(localPaginationDetailsWithFilter.cacheKey),
    );
    expect(
      paginationDetailsWithFilter.noPaginationCacheKey,
      equals(localPaginationDetailsWithFilter.noPaginationCacheKey),
    );
    expect(
      localPaginationDetails.cacheKey,
      equals(paginationDetails.cacheKey),
    );
    expect(
      localPaginationDetails.noPaginationCacheKey,
      equals(paginationDetails.noPaginationCacheKey),
    );
    expect(
      page2Details.noPaginationCacheKey,
      equals(localPage2Details.noPaginationCacheKey),
    );
    expect(
      page2Details.cacheKey,
      equals(localPage2Details.cacheKey),
    );
  });

  test(
    'RequestDetails and pagination RequestDetails share noPaginationCacheKey',
    () {
      expect(details.cacheKey, equals(paginationDetails.noPaginationCacheKey));
      expect(
        details.cacheKey,
        equals(localPaginationDetails.noPaginationCacheKey),
      );
      expect(
        details.cacheKey,
        equals(localDetails.noPaginationCacheKey),
      );
    },
  );

  test('Details and paginated Details do not share cacheKeys', () {
    expect(details.cacheKey, isNot(equals(paginationDetails.cacheKey)));
    expect(details.cacheKey, isNot(equals(localPaginationDetails.cacheKey)));
  });

  test('Filters bust cacheKey matces', () {
    expect(
      details.cacheKey,
      isNot(equals(localPaginationDetailsWithFilter.noPaginationCacheKey)),
    );
    expect(
      details.cacheKey,
      isNot(equals(localPaginationDetailsWithFilter.cacheKey)),
    );
  });
  test('Paginated details have same noPaginationCacheKey but '
      'different cacheKeys', () {
    expect(
      paginationDetails.noPaginationCacheKey,
      equals(page2Details.noPaginationCacheKey),
    );
    expect(paginationDetails.cacheKey, isNot(equals(page2Details.cacheKey)));
  });
  test('Paginated details with same filters have same noPaginationCacheKey but '
      'different cacheKeys', () {
    expect(
      paginationDetailsWithFilter.noPaginationCacheKey,
      equals(page2DetailsWithFilter.noPaginationCacheKey),
    );
    expect(
      paginationDetailsWithFilter.cacheKey,
      isNot(equals(page2DetailsWithFilter.cacheKey)),
    );
  });

  group('copyWith', () {
    const filterA = MsgStartsWithFilter('abc');
    const filterB = MsgStartsWithFilter('xyz');

    test('preserves all fields when omitted', () {
      final original = RequestDetails(
        allowExpired: true,
        filter: filterA,
        forceInsert: true,
        pagination: Pagination.page(2, pageSize: 10),
        requestType: .refresh,
        shouldRetry: false,
        ttl: const Duration(minutes: 5),
      );

      final copy = original.copyWith();
      expect(copy, equals(original));
      expect(copy.allowExpired, isTrue);
      expect(copy.filter, equals(filterA));
      expect(copy.forceInsert, isTrue);
      expect(copy.pagination, equals(Pagination.page(2, pageSize: 10)));
      expect(copy.requestType, RequestType.refresh);
      expect(copy.shouldRetry, isFalse);
      expect(copy.ttl, const Duration(minutes: 5));
    });

    test('allowExpired transitions in every direction', () {
      final d0 = RequestDetails(); // null
      expect(d0.allowExpired, isNull);

      final d1 = d0.copyWith(allowExpired: true);
      expect(d1.allowExpired, isTrue);

      final d2 = d1.copyWith(allowExpired: false);
      expect(d2.allowExpired, isFalse);

      final d3 = d2.copyWith(allowExpired: true);
      expect(d3.allowExpired, isTrue);

      final d4 = d3.copyWith(allowExpired: null);
      expect(d4.allowExpired, isNull);

      final d5 = d2.copyWith(allowExpired: null);
      expect(d5.allowExpired, isNull);
    });

    test('filter transitions in every direction', () {
      final d0 = RequestDetails(); // null
      expect(d0.filter, isNull);

      final d1 = d0.copyWith(filter: filterA);
      expect(d1.filter, equals(filterA));

      final d2 = d1.copyWith(filter: filterB);
      expect(d2.filter, equals(filterB));

      final d3 = d2.copyWith(filter: null);
      expect(d3.filter, isNull);
    });

    test('forceInsert transitions in both directions', () {
      final d0 = RequestDetails(); // false
      expect(d0.forceInsert, isFalse);

      final d1 = d0.copyWith(forceInsert: true);
      expect(d1.forceInsert, isTrue);

      final d2 = d1.copyWith(forceInsert: false);
      expect(d2.forceInsert, isFalse);
    });

    test('pagination transitions in every direction', () {
      final p1 = Pagination.page(1, pageSize: 10);
      final p2 = Pagination.cursor('cursor-2', pageSize: 25);

      final d0 = RequestDetails(); // null
      expect(d0.pagination, isNull);

      final d1 = d0.copyWith(pagination: p1);
      expect(d1.pagination, equals(p1));

      final d2 = d1.copyWith(pagination: p2);
      expect(d2.pagination, equals(p2));

      final d3 = d2.copyWith(pagination: null);
      expect(d3.pagination, isNull);
    });

    test('requestType transitions across all RequestType values', () {
      var current = RequestDetails(); // global
      expect(current.requestType, RequestType.global);

      for (final next in [
        RequestType.local,
        RequestType.allLocal,
        RequestType.refresh,
        RequestType.global,
      ]) {
        current = current.copyWith(requestType: next);
        expect(current.requestType, next);
      }
    });

    test('shouldRetry transitions in both directions', () {
      final d0 = RequestDetails(); // true
      expect(d0.shouldRetry, isTrue);

      final d1 = d0.copyWith(shouldRetry: false);
      expect(d1.shouldRetry, isFalse);

      final d2 = d1.copyWith(shouldRetry: true);
      expect(d2.shouldRetry, isTrue);
    });

    test('ttl transitions in every direction', () {
      const ttl1 = Duration(seconds: 5);
      const ttl2 = Duration(minutes: 10);

      final d0 = RequestDetails(); // null
      expect(d0.ttl, isNull);

      final d1 = d0.copyWith(ttl: ttl1);
      expect(d1.ttl, equals(ttl1));

      final d2 = d1.copyWith(ttl: ttl2);
      expect(d2.ttl, equals(ttl2));

      final d3 = d2.copyWith(ttl: null);
      expect(d3.ttl, isNull);
    });
  });
}
