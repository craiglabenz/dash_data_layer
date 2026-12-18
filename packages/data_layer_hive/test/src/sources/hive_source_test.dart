import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/data_layer_hive.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../../operation_builders.dart';
import '../models/test_model.dart';

class MockHive extends Mock implements HiveInterface {}

class MockRequestBox extends Mock implements Box<Set<String>> {}

class MockItemsBox extends Mock implements Box<TestModel> {}

class MockDateTimeBox extends Mock implements Box<DateTime> {}

// Cannot pre-type Maps with Hive
// ignore: strict_raw_type
class MockPaginationCacheBox extends Mock implements Box<Map> {}

void main() {
  final details = RequestDetails();
  const ttl = Duration(microseconds: 1);
  final ttlDetails = RequestDetails(ttl: ttl);

  group('HiveSource', () {
    late HiveSource<TestModel> source;
    late HiveInterface mockHive;
    late Box<TestModel> mockItemsBox;
    late Box<Set<String>> mockRequestBox;
    late Box<DateTime> mockRequestCacheKeyExpiryBox;
    late Box<DateTime> mockItemsExpiryBox;

    // Cannot pre-type Maps with Hive
    // ignore: strict_raw_type
    late Box<Map> mockPaginationCacheBox;

    setUp(() async {
      mockHive = MockHive();
      mockItemsBox = MockItemsBox();
      mockRequestBox = MockRequestBox();
      mockPaginationCacheBox = MockPaginationCacheBox();
      mockRequestCacheKeyExpiryBox = MockDateTimeBox();
      mockItemsExpiryBox = MockDateTimeBox();
      source = HiveSource(
        bindings: TestModel.bindings,
        boxName: 'test_box',
        hiveInit: Future.value(),
        hive: mockHive,
      );
      when(
        () => mockHive.openBox<TestModel>(any()),
      ).thenAnswer((_) => Future.value(mockItemsBox));
      when(
        () => mockHive.openBox<Set<String>>(any(that: isA<String>())),
      ).thenAnswer((_) => Future.value(mockRequestBox));
      when(
        () => mockHive.openBox<DateTime>('test_box_requests_expiry'),
      ).thenAnswer((_) => Future.value(mockRequestCacheKeyExpiryBox));
      when(
        () => mockHive.openBox<DateTime>('test_box_items_expiry'),
      ).thenAnswer((_) => Future.value(mockItemsExpiryBox));
      when(
        // ignore: strict_raw_type
        () => mockHive.openBox<Map>(any(that: isA<String>())),
      ).thenAnswer((_) => Future.value(mockPaginationCacheBox));
    });

    test(
      'setItem and getById',
      () async {
        final item = TestModel.randomId();

        when(() => mockItemsBox.get(item.id)).thenReturn(null);
        when(
          () => mockItemsBox.put(item.id, item),
        ).thenAnswer((_) => Future.value());

        final writeResult = await source.setItem(gwo(item, details));
        expect(writeResult, isSuccess);
        verifyNever(() => mockItemsExpiryBox.put(item.id, any()));

        when(() => mockItemsBox.get(item.id)).thenReturn(item);
        final readResult = await source.getById(gro(item.id!, details));
        expect(readResult, isSuccess);
        expect((readResult as ReadSuccess<TestModel>).item, item);
      },
      timeout: const Timeout(Duration(milliseconds: 10)),
    );

    test('setItem then read with expired ttl', () async {
      final item = TestModel.randomId();

      when(
        () => mockItemsBox.put(item.id, item),
      ).thenAnswer((_) => Future.value());

      when(
        () => mockItemsExpiryBox.put(item.id, any()),
      ).thenAnswer((_) => Future.value());

      final writeResult = await source.setItem(gwo(item, ttlDetails));
      verify(
        () => mockItemsExpiryBox.put(item.id, any()),
      ).called(1);
      expect(writeResult, isSuccess);

      when(() => mockItemsBox.get(item.id)).thenReturn(item);
      when(
        () => mockItemsExpiryBox.get(item.id),
      ).thenReturn(DateTime.now().add(const Duration(days: 1)));

      final readResult = await source.getById(gro(item.id!, details));
      expect(readResult, isSuccess);
      expect(readResult.itemOrRaise(), item);
    });

    test(
      'read expired item returns null unless allowExpired is true',
      () async {
      final item = TestModel.randomId();
      when(() => mockItemsBox.get(item.id)).thenReturn(item);
      when(
        () => mockItemsExpiryBox.get(item.id),
      ).thenReturn(DateTime.now().subtract(const Duration(minutes: 5)));

      final missResult = await source.getById(
        gro(item.id!, RequestDetails.read()),
      );
      expect(missResult.itemOrRaise(), isNull);

      final hitResult = await source.getById(
        gro(item.id!, RequestDetails.read(allowExpired: true)),
      );
      expect(hitResult.itemOrRaise(), item);
    });

    test('setItem then read with fresh ttl', () async {
      final item = TestModel.randomId();

      when(
        () => mockItemsBox.put(item.id, item),
      ).thenAnswer((_) => Future.value());

      when(
        () => mockItemsExpiryBox.put(item.id, any()),
      ).thenAnswer((_) => Future.value());

      final writeResult = await source.setItem(gwo(item, ttlDetails));
      verify(
        () => mockItemsExpiryBox.put(item.id, any()),
      ).called(1);
      expect(writeResult, isSuccess);

      when(() => mockItemsBox.get(item.id)).thenReturn(item);
      when(
        () => mockItemsExpiryBox.get(item.id),
      ).thenReturn(DateTime.now().subtract(ttl));

      final readResult = await source.getById(gro(item.id!, details));
      expect(readResult, isSuccess);
      expect(readResult.itemOrRaise(), isNull);
    });

    test(
      'setItem will set Id with CreationBindings',
      () async {
        const item = TestModel();
        final itemWithId = item.copyWith(id: 'abc');
        when(
          () => mockItemsBox.put('abc', itemWithId),
        ).thenAnswer((_) => Future.value());

        final writeResult = await source.setItem(gwo(item, details));
        expect(writeResult, isSuccess);
        expect((writeResult as WriteSuccess<TestModel>).item, itemWithId);
      },
      timeout: const Timeout(Duration(milliseconds: 10)),
    );

    test(
      'setItems and getByIds',
      () async {
        final item1 = TestModel.randomId();
        final item2 = TestModel.randomId();
        final items = [item1, item2];

        when(() => mockItemsBox.get(item1.id)).thenReturn(null);
        when(
          () => mockItemsBox.put(item1.id, item1),
        ).thenAnswer((_) => Future.value());

        when(() => mockItemsBox.get(item2.id)).thenReturn(null);
        when(
          () => mockItemsBox.put(item2.id, item2),
        ).thenAnswer((_) => Future.value());

        when(
          () => mockRequestBox.put(details.cacheKey, {item1.id!, item2.id!}),
        ).thenAnswer((_) => Future.value());

        when(
          () => mockItemsBox.putAll({item1.id: item1, item2.id: item2}),
        ).thenAnswer((_) => Future.value());

        final writeResult = await source.setItems(gwlo(items, details));
        expect(writeResult, isSuccess);

        verify(
          () => mockRequestBox.put(details.cacheKey, {item1.id!, item2.id!}),
        ).called(1);
        verify(
          () => mockItemsBox.putAll({item1.id: item1, item2.id: item2}),
        ).called(1);
      },
      timeout: const Timeout(Duration(milliseconds: 10)),
    );

    test(
      'deleteIds',
      () async {
        final item = TestModel.randomId();
        final ids = {item.id!};

        when(() => mockItemsBox.get(item.id)).thenReturn(null);
        when(
          () => mockItemsBox.put(item.id, item),
        ).thenAnswer((_) => Future.value());

        await source.setItem(gwo(item, details));

        when(
          () => mockItemsBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());
        when(
          () => mockItemsExpiryBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());
        when(
          () => mockRequestCacheKeyExpiryBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());

        // Mock cache interactions for deleteIds
        when(() => mockRequestBox.keys).thenReturn([]);
        when(mockRequestBox.toMap).thenReturn({});
        when(mockItemsExpiryBox.toMap).thenReturn({});
        when(mockRequestCacheKeyExpiryBox.toMap).thenReturn({});
        when(() => mockPaginationCacheBox.keys).thenReturn([]);
        when(() => mockRequestBox.clear()).thenAnswer((_) => Future.value(0));
        when(
          () => mockPaginationCacheBox.clear(),
        ).thenAnswer((_) => Future.value(0));

        await source.deleteIds(ids);

        verify(() => mockItemsBox.deleteAll(ids)).called(1);
      },
      timeout: const Timeout(Duration(milliseconds: 10)),
    );

    test(
      'clear',
      () async {
        when(mockItemsBox.clear).thenAnswer((_) => Future.value(0));
        when(mockRequestBox.clear).thenAnswer((_) => Future.value(0));
        when(mockItemsExpiryBox.clear).thenAnswer((_) => Future.value(0));
        when(
          mockRequestCacheKeyExpiryBox.clear,
        ).thenAnswer((_) => Future.value(0));
        when(
          () => mockPaginationCacheBox.clear(),
        ).thenAnswer((_) => Future.value(0));

        await source.clear();

        verify(() => mockItemsBox.clear()).called(1);
        verify(() => mockRequestBox.clear()).called(1);
        verify(() => mockItemsExpiryBox.clear()).called(1);
        verify(() => mockRequestCacheKeyExpiryBox.clear()).called(1);
      },
      timeout: const Timeout(Duration(milliseconds: 10)),
    );

    test('readAll with all fresh data', () async {
      final item1 = TestModel.randomId();
      final item2 = TestModel.randomId();

      when(mockItemsBox.toMap).thenReturn({item1.id: item1, item2.id: item2});
      when(
        mockItemsExpiryBox.toMap,
      ).thenReturn({
        item1.id: DateTime.now().add(const Duration(days: 1)),
        item2.id: DateTime.now().add(const Duration(days: 1)),
      });
      final readResult = await source.getItems(
        grlo(RequestDetails(requestType: .allLocal)),
      );
      expect(readResult, isSuccess);
      expect(readResult.itemsOrRaise(), [item1, item2]);
    });

    test('readAll with all mixed expired and evergreen data', () async {
      final item1 = TestModel.randomId();
      final item2 = TestModel.randomId();

      when(mockItemsBox.toMap).thenReturn({item1.id: item1, item2.id: item2});
      when(
        mockItemsExpiryBox.toMap,
      ).thenReturn({
        item1.id: DateTime.now().subtract(const Duration(days: 1)),
      });
      final readResult = await source.getItems(
        grlo(RequestDetails(requestType: .allLocal)),
      );
      expect(readResult, isSuccess);
      expect(readResult.itemsOrRaise(), [item2]);
    });

    test('readAll with mixed expiries', () async {
      final item1 = TestModel.randomId();
      final item2 = TestModel.randomId();

      when(mockItemsBox.toMap).thenReturn({item1.id: item1, item2.id: item2});
      when(
        mockItemsExpiryBox.toMap,
      ).thenReturn({
        item1.id: DateTime.now().add(const Duration(days: 1)),
        item2.id: DateTime.now().subtract(const Duration(days: 1)),
      });
      final readResult = await source.getItems(
        grlo(RequestDetails(requestType: .allLocal)),
      );
      expect(readResult, isSuccess);
      expect(readResult.itemsOrRaise(), [item1]);
    });

    test(
      'getById deletes key and returns null if deserialization throws',
      () async {
        when(() => mockItemsBox.get('corrupt_id')).thenThrow(TypeError());
        when(
          () => mockItemsBox.delete('corrupt_id'),
        ).thenAnswer((_) => Future.value());

        final readResult = await source.getById(gro('corrupt_id', details));
        expect(readResult, isSuccess);
        expect(readResult.itemOrRaise(), isNull);
        verify(() => mockItemsBox.delete('corrupt_id')).called(1);
      },
    );

    test(
      'readAll falls back to key-by-key and evicts failed keys if toMap throws',
      () async {
        final validItem = TestModel.randomId();

        when(mockItemsBox.toMap).thenThrow(TypeError());
        when(() => mockItemsBox.keys).thenReturn(['corrupt_id', validItem.id]);
        when(() => mockItemsBox.get('corrupt_id')).thenThrow(TypeError());
        when(() => mockItemsBox.get(validItem.id)).thenReturn(validItem);
        when(
          () => mockItemsBox.delete('corrupt_id'),
        ).thenAnswer((_) => Future.value());
        when(mockItemsExpiryBox.toMap).thenReturn({});

        final readResult = await source.getItems(
          grlo(RequestDetails(requestType: .allLocal)),
        );

        expect(readResult, isSuccess);
        expect(readResult.itemsOrRaise(), [validItem]);
        verify(() => mockItemsBox.delete('corrupt_id')).called(1);
      },
    );

    test(
      'deleteItem removes item from items box and updates request box',
      () async {
        final item = TestModel.randomId();
        final ids = {item.id!};
        when(
          () => mockItemsBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());
        when(
          () => mockItemsExpiryBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());
        when(() => mockRequestBox.keys).thenReturn([]);
        when(mockRequestBox.toMap).thenReturn({
          details.cacheKey: {item.id!},
        });
        when(mockItemsExpiryBox.toMap).thenReturn({});
        when(mockRequestCacheKeyExpiryBox.toMap).thenReturn({});
        when(() => mockRequestCacheKeyExpiryBox.keys).thenReturn([]);
        when(() => mockPaginationCacheBox.keys).thenReturn([]);
        when(
          () => mockRequestBox.delete(details.cacheKey),
        ).thenAnswer((_) => Future.value());
        when(
          () => mockRequestCacheKeyExpiryBox.delete(details.cacheKey),
        ).thenAnswer((_) => Future.value());
        when(mockPaginationCacheBox.toMap).thenReturn({});

        final result = await source.deleteItem(gdo(item.id!, details));
        expect(result, isSuccess);
        verify(() => mockItemsBox.deleteAll(ids)).called(1);
      },
    );

    test(
      'deleteItems purges cached items and clears request',
      () async {
        final item = TestModel.randomId();
        final ids = {item.id!};
        when(() => mockRequestBox.get(details.cacheKey)).thenReturn({item.id!});
        when(
          () => mockItemsBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());
        when(
          () => mockItemsExpiryBox.deleteAll(ids),
        ).thenAnswer((_) => Future.value());
        when(() => mockRequestBox.keys).thenReturn([]);
        when(mockRequestBox.toMap).thenReturn({
          details.cacheKey: {item.id!},
        });
        when(mockItemsExpiryBox.toMap).thenReturn({});
        when(mockRequestCacheKeyExpiryBox.toMap).thenReturn({});
        when(() => mockRequestCacheKeyExpiryBox.keys).thenReturn([]);
        when(() => mockPaginationCacheBox.keys).thenReturn([]);
        when(
          () => mockRequestBox.delete(details.cacheKey),
        ).thenAnswer((_) => Future.value());
        when(
          () => mockRequestCacheKeyExpiryBox.delete(details.cacheKey),
        ).thenAnswer((_) => Future.value());
        when(mockPaginationCacheBox.toMap).thenReturn({});

        final result = await source.deleteItems(gdlo(details));
        expect(result, isSuccess);
        verify(() => mockItemsBox.deleteAll(ids)).called(1);
        verify(
          () => mockRequestBox.delete(details.cacheKey),
        ).called(greaterThanOrEqualTo(1));
      },
    );

    test(
      'does not implement MessageWriteMixin',
      () {
        expect(source, isNot(isA<MessageWriteMixin<TestModel>>()));
      },
    );

    test('honors default ttl passed to HiveSource constructor', () async {
      final now = DateTime.utc(2026);
      const defaultTtl = Duration(minutes: 5);
      final ttlSource = HiveSource<TestModel>(
        bindings: TestModel.bindings,
        boxName: 'test_box',
        hiveInit: Future.value(),
        hive: mockHive,
        ttl: defaultTtl,
        now: () => now,
      );

      const item = TestModel(id: 'ttl-1', msg: 'hello');
      when(() => mockItemsBox.put('ttl-1', item)).thenAnswer((_) async {});
      when(
        () => mockItemsExpiryBox.put('ttl-1', now.add(defaultTtl)),
      ).thenAnswer((_) async {});

      final result = await ttlSource.setItem(gwo(item, details));
      expect(result, isSuccess);
      verify(
        () => mockItemsExpiryBox.put('ttl-1', now.add(defaultTtl)),
      ).called(1);
    });
  });
}
