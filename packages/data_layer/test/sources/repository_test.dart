import 'package:data_layer/data_layer.dart';
import 'package:test/test.dart';

import '../models/test_model.dart';

void main() {
  final sl = FakeSourceList<TestModel>(TestModel.bindings)
    ..addObj(const TestModel(id: 'does not matter'));
  final repo = Repository<TestModel>(sl);
  const TestModel obj = TestModel(id: 'also does not matter');

  group('Repository methods should pass through to SourceList', () {
    final emptyDetails = RequestDetails();
    test('including getById', () async {
      expect(
        await repo.getById('also does not matter', details: emptyDetails),
        isA<TestModel>(),
      );
    }, timeout: const Timeout(Duration(seconds: 1)));
    test(
      'including getById with missingIds',
      () async {
        final (items, missingIds) = await repo.getByIds({
          'also does not matter',
        }, details: emptyDetails);
        expect(items, isA<List<TestModel>>());
        expect(missingIds, isA<Set<String>>());
      },
      timeout: const Timeout(Duration(seconds: 1)),
    );

    test(
      'including getItems',
      () async {
        expect(
          await repo.getItems(details: emptyDetails),
          isA<List<TestModel>>(),
        );
      },
      timeout: const Timeout(Duration(seconds: 1)),
    );
    test(
      'including setItem',
      () async {
        expect(
          await repo.setItem(obj, details: emptyDetails),
          isA<TestModel>(),
        );
      },
      timeout: const Timeout(Duration(seconds: 1)),
    );
    test(
      'including setItems',
      () async {
        expect(
          await repo.setItems([obj], details: emptyDetails),
          isA<List<TestModel>>(),
        );
      },
      timeout: const Timeout(Duration(seconds: 1)),
    );

    test('including watch', () async {
      final stream = repo.watch('also does not matter', details: emptyDetails);
      final futureFirst = stream.first;

      await Future<void>.delayed(const Duration(milliseconds: 10));
      sl.watchController.add(
        ReadResult<TestModel>.success(obj, details: emptyDetails),
      );
      expect(await futureFirst, isA<TestModel>());
    }, timeout: const Timeout(Duration(seconds: 1)));

    test('including watchList', () async {
      final stream = repo.watchList(details: emptyDetails);
      final futureFirst = stream.first;

      await Future<void>.delayed(const Duration(milliseconds: 10));
      sl.watchListController.add(
        ReadListResult<TestModel>.fromList(
              [obj],
              emptyDetails,
              const {},
              TestModel.bindings.getId,
            )
            as ReadListSuccess<TestModel>,
      );
      expect(await futureFirst, isA<List<TestModel>>());
    }, timeout: const Timeout(Duration(seconds: 1)));

    test('including watchByIds', () async {
      final stream = repo.watchByIds(
        {'also does not matter'},
        details: emptyDetails,
      );
      final futureFirst = stream.first;

      await Future<void>.delayed(const Duration(milliseconds: 10));
      sl.watchByIdsController.add(
        ReadListResult<TestModel>.fromList(
              [obj],
              emptyDetails,
              const {},
              TestModel.bindings.getId,
            )
            as ReadListSuccess<TestModel>,
      );
      final (items, missing) = await futureFirst;
      expect(items, isA<List<TestModel>>());
      expect(missing, isA<Set<String>>());
    }, timeout: const Timeout(Duration(seconds: 1)));

    test(
      'getByIdAllowExpired, getByIdsAllowExpired, and getItemsAllowExpired '
      'forward allowExpired=true and return isStale',
      () async {
        var clock = DateTime(2026);
        final local = LocalMemorySource<TestModel>(
          bindings: TestModel.bindings,
          now: () => clock,
        );
        final realRepo = Repository<TestModel>(
          SourceList<TestModel>(
            bindings: TestModel.bindings,
            sources: [local],
          ),
          getTime: () => clock,
        );

        await realRepo.setItems(
          [obj],
          details: RequestDetails(
            requestType: .local,
            ttl: const Duration(seconds: 1),
          ),
        );

        // Fresh read returns isStale=false.
        final (freshItem, freshStale) = await realRepo.getByIdAllowExpired(
          obj.id!,
          details: RequestDetails(requestType: .local),
        );
        expect(freshItem, equals(obj));
        expect(freshStale, isFalse);

        // Advance clock past TTL.
        clock = clock.add(const Duration(seconds: 5));

        final (staleItem, byIdStale) = await realRepo.getByIdAllowExpired(
          obj.id!,
          details: RequestDetails(requestType: .local),
        );
        expect(staleItem, equals(obj));
        expect(byIdStale, isTrue);

        final (staleByIds, missingIds, byIdsStale) = await realRepo
            .getByIdsAllowExpired(
              {obj.id!, 'missing'},
              details: RequestDetails(requestType: .local),
            );
        expect(staleByIds, equals([obj]));
        expect(missingIds, equals({'missing'}));
        expect(byIdsStale, isTrue);

        final (staleItems, listStale) = await realRepo.getItemsAllowExpired(
          details: RequestDetails(requestType: .local),
        );
        expect(staleItems, equals([obj]));
        expect(listStale, isTrue);

        await realRepo.close();
      },
    );

    test(
      'asserts when calling non-AllowExpired read methods while allowExpired '
      'is active',
      () async {
        final allowExpiredRepo = Repository<TestModel>(
          SourceList<TestModel>(
            bindings: TestModel.bindings,
            sources: [
              LocalMemorySource<TestModel>(bindings: TestModel.bindings),
            ],
            allowExpiredByDefault: true,
          ),
        );

        expect(
          () => allowExpiredRepo.getById(obj.id!),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => allowExpiredRepo.getByIds({obj.id!}),
          throwsA(isA<AssertionError>()),
        );
        expect(
          allowExpiredRepo.getItems,
          throwsA(isA<AssertionError>()),
        );

        // Explicit opt-out via allowExpired: false is permitted.
        expect(
          await allowExpiredRepo.getItems(
            details: RequestDetails(allowExpired: false),
          ),
          isEmpty,
        );

        // Passing allowExpired: true to non-AllowExpired method also asserts.
        expect(
          () => repo.getItems(details: RequestDetails(allowExpired: true)),
          throwsA(isA<AssertionError>()),
        );

        await allowExpiredRepo.close();
      },
    );
  });
}
