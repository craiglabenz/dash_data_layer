import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:data_layer/data_layer.dart';
import 'package:data_layer_hive/src/retries/hive_operations_persistence.dart';
import 'package:hive_ce/hive.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../src/models/test_model.dart';

class MockHive extends Mock implements HiveInterface {}

class MockBox extends Mock implements Box<String> {}

class _RecordingScheduler implements Scheduler {
  final delays = <Duration>[];
  final _callbacks = <void Function()>[];

  @override
  ITimer schedule(Duration delay, void Function() callback) {
    delays.add(delay);
    _callbacks.add(callback);
    return TestFriendlyTimer()..start(delay, callback);
  }
}

void main() {
  group('HiveOperationsPersistence (unit)', () {
    late HiveOperationsPersistence<TestModel> persistence;
    late HiveInterface mockHive;
    late Box<String> mockSavedBox;
    late Box<String> mockScheduledBox;

    setUp(() {
      mockHive = MockHive();
      mockSavedBox = MockBox();
      mockScheduledBox = MockBox();

      when(
        () => mockHive.openBox<String>('test_saved'),
      ).thenAnswer((_) async => mockSavedBox);
      when(
        () => mockHive.openBox<String>('test_scheduled'),
      ).thenAnswer((_) async => mockScheduledBox);

      when(() => mockScheduledBox.keys).thenReturn([]);

      persistence = HiveOperationsPersistence<TestModel>(
        name: 'test',
        hiveInit: Future.value(),
        bindings: TestModel.bindings,
        hive: mockHive,
        scheduler: TestFriendlyScheduler(),
      );
    });

    test(
      'save puts operation in saved box and removes from scheduled box',
      () async {
      final operation = Operation<TestModel>.getItem(
        operationId: '1',
        itemId: 'id-1',
        details: RequestDetails(),
        createdAt: DateTime.now(),
      );
      final serializedRetryOperation = jsonEncode(
        operation.retry<ReadOperation<TestModel>>().toJson(
          TestModel.bindings.toJson,
        ),
      );

      when(
        () => mockSavedBox.put('1', serializedRetryOperation),
      ).thenAnswer((_) async {});
      when(() => mockScheduledBox.delete('1')).thenAnswer((_) async {});

      await persistence.save(operation);

      verify(
        () => mockSavedBox.put('1', serializedRetryOperation),
      ).called(1);
      verify(() => mockScheduledBox.delete('1')).called(1);
    });

    test(
      'schedule puts operation in scheduled box and keeps it until '
      'markComplete',
      () async {
        final operation = Operation<TestModel>.getItem(
          operationId: '1',
          itemId: 'id-1',
          details: RequestDetails(),
          createdAt: DateTime.now(),
          attemptNumber: 1,
        );

        when(
          () => mockScheduledBox.put('1', any()),
        ).thenAnswer((_) async {});
        when(() => mockSavedBox.delete('1')).thenAnswer((_) async {});
        when(() => mockScheduledBox.delete('1')).thenAnswer((_) async {});

        final completer = Completer<void>();
        final results = <Operation<TestModel>>[];
        final subscription = persistence.onRetryOperation().listen(
          (operation) {
            results.add(operation);
            completer.complete();
          },
        );

        await persistence.schedule(operation);
        await completer.future;

        verify(() => mockScheduledBox.put('1', any())).called(1);
        verify(() => mockSavedBox.delete('1')).called(1);
        expect(results, hasLength(1));
        expect(results.first.operationId, '1');
        expect(results.first.attemptNumber, 2);

        // Not deleted from scheduledBox until markComplete is called.
        verifyNever(() => mockScheduledBox.delete('1'));

        await persistence.markComplete(operation);
        verify(() => mockSavedBox.delete('1')).called(1);
        verify(() => mockScheduledBox.delete('1')).called(1);

        await subscription.cancel();
      },
      timeout: const Timeout(Duration(milliseconds: 100)),
    );

    test(
      'getOperations retrieves from saved box without deleting',
      () async {
        final operation = Operation<TestModel>.getItem(
          operationId: 'abc',
          itemId: 'id-1',
          details: RequestDetails(),
          createdAt: DateTime.now(),
        );
        final raw = jsonEncode(operation.toJson(TestModel.bindings.toJson));

        when(() => mockSavedBox.keys).thenReturn(['abc']);
        when(() => mockSavedBox.get('abc')).thenReturn(raw);

        final saved = await persistence.getOperations(scheduled: false);

        expect(saved, hasLength(1));
        expect(saved.first.operationId, 'abc');
        verifyNever(() => mockSavedBox.delete('abc'));
        verifyNever(() => mockSavedBox.deleteAll(any()));
      },
    );

    test(
      'initialization automatically re-schedules operations from scheduled box',
      () async {
      final operation = Operation<TestModel>.getItem(
        operationId: '1',
        itemId: 'id-1',
        details: RequestDetails(),
        createdAt: DateTime.now(),
        attemptNumber: 1,
      );
      final raw = jsonEncode({
        'operation': operation.toJson(TestModel.bindings.toJson),
        'nextRetryAt': DateTime.now().toIso8601String(),
      });

      final mockHive2 = MockHive();
      final mockScheduledBox2 = MockBox();
      final mockSavedBox2 = MockBox();

      when(
        () => mockHive2.openBox<String>('test2_saved'),
      ).thenAnswer((_) async => mockSavedBox2);
      when(
        () => mockHive2.openBox<String>('test2_scheduled'),
      ).thenAnswer((_) async => mockScheduledBox2);

      when(() => mockScheduledBox2.keys).thenReturn(['1']);
      when(() => mockScheduledBox2.get('1')).thenReturn(raw);

      final persistence2 = HiveOperationsPersistence<TestModel>(
        name: 'test2',
        hiveInit: Future.value(),
        bindings: TestModel.bindings,
        hive: mockHive2,
        scheduler: TestFriendlyScheduler(),
      );

      final results = <Operation<TestModel>>[];
      final subscription = persistence2.onRetryOperation().listen(results.add);

      await persistence2.ready;

      expect(results, hasLength(1));
      expect(results.first.operationId, '1');

      await subscription.cancel();
      when(mockSavedBox2.close).thenAnswer((_) async {});
      when(mockScheduledBox2.close).thenAnswer((_) async {});
      await persistence2.close();
    });

    test('close closes both boxes', () async {
      when(() => mockSavedBox.close()).thenAnswer((_) async {});
      when(() => mockScheduledBox.close()).thenAnswer((_) async {});

      await persistence.ready;
      await persistence.close();

      verify(() => mockSavedBox.close()).called(1);
      verify(() => mockScheduledBox.close()).called(1);
    });
  });

  group('HiveOperationsPersistence (real Hive binary serializer)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('hive_ops_persistence_');
      Hive.init(tempDir.path);
    });

    tearDown(() async {
      await Hive.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'persists WriteOperation with nested RequestDetails across simulated '
      'app restart',
      () async {
        var now = DateTime(2026);
        final scheduler1 = _RecordingScheduler();

        final persistence1 = HiveOperationsPersistence<TestModel>(
          name: 'writes_restart',
          hiveInit: Future.value(),
          bindings: TestModel.bindings,
          scheduler: scheduler1,
          maxWait: const Duration(seconds: 5),
          getTime: () => now,
        );

        final writeOp = Operation<TestModel>.setItem(
          operationId: 'write-1',
          item: const TestModel(id: 'm-1', msg: 'hello world'),
          details: RequestDetails(
            pagination: Pagination.page(2, pageSize: 25),
          ),
          createdAt: now,
          attemptNumber: 4, // 2^4 = 16s, capped by maxWait = 5s
        );

        await persistence1.schedule(writeOp);
        expect(scheduler1.delays, [const Duration(seconds: 5)]);

        // Simulate app restart BEFORE markComplete is ever called.
        await persistence1.close();

        // Advance wall-clock time by 3s; 2s should remain on restart.
        now = now.add(const Duration(seconds: 3));
        final scheduler2 = _RecordingScheduler();
        final persistence2 = HiveOperationsPersistence<TestModel>(
          name: 'writes_restart',
          hiveInit: Future.value(),
          bindings: TestModel.bindings,
          scheduler: scheduler2,
          getTime: () => now,
        );

        final emitted = <Operation<TestModel>>[];
        final sub = persistence2.onRetryOperation().listen(emitted.add);
        await persistence2.ready;

        expect(scheduler2.delays, [const Duration(seconds: 2)]);
        expect(emitted, hasLength(1));
        final retried = emitted.first as WriteOperation<TestModel>;
        expect(retried.operationId, 'write-1');
        expect(retried.item, const TestModel(id: 'm-1', msg: 'hello world'));
        expect(retried.attemptNumber, 5);
        expect(
          retried.details.pagination,
          Pagination.page(2, pageSize: 25),
        );

        // If the app restarts again before markComplete, the operation is still
        // durably persisted and re-emitted with Duration.zero (since
        // nextRetryAt is now in the past).
        await sub.cancel();
        await persistence2.close();

        now = now.add(const Duration(seconds: 10));
        final scheduler3 = _RecordingScheduler();
        final persistence3 = HiveOperationsPersistence<TestModel>(
          name: 'writes_restart',
          hiveInit: Future.value(),
          bindings: TestModel.bindings,
          scheduler: scheduler3,
          getTime: () => now,
        );

        final emitted3 = <Operation<TestModel>>[];
        final sub3 = persistence3.onRetryOperation().listen(emitted3.add);
        await persistence3.ready;

        expect(scheduler3.delays, [Duration.zero]);
        expect(emitted3, hasLength(1));
        expect(emitted3.first.operationId, 'write-1');

        // Once markComplete is called, a subsequent restart has nothing left.
        await persistence3.markComplete(emitted3.first);
        await sub3.cancel();
        await persistence3.close();

        final scheduler4 = _RecordingScheduler();
        final persistence4 = HiveOperationsPersistence<TestModel>(
          name: 'writes_restart',
          hiveInit: Future.value(),
          bindings: TestModel.bindings,
          scheduler: scheduler4,
          getTime: () => now,
        );
        await persistence4.ready;
        expect(scheduler4.delays, isEmpty);
        await persistence4.close();
      },
    );

    test(
      'persists saved connectivity operations across restart via real Hive',
      () async {
        final now = DateTime(2026);
        final persistence1 = HiveOperationsPersistence<TestModel>(
          name: 'saved_restart',
          hiveInit: Future.value(),
          bindings: TestModel.bindings,
          scheduler: TestFriendlyScheduler(),
          getTime: () => now,
        );

        final writeListOp = Operation<TestModel>.setItems(
          operationId: 'wl-1',
          items: const [
            TestModel(id: '1', msg: 'a'),
            TestModel(id: '2', msg: 'b'),
          ],
          details: RequestDetails(),
          createdAt: now,
        );

        await persistence1.save(writeListOp);
        await persistence1.close();

        final persistence2 = HiveOperationsPersistence<TestModel>(
          name: 'saved_restart',
          hiveInit: Future.value(),
          bindings: TestModel.bindings,
          scheduler: TestFriendlyScheduler(),
          getTime: () => now,
        );

        final saved = await persistence2.getOperations(scheduled: false);
        expect(saved, hasLength(1));
        final restored = saved.first as WriteListOperation<TestModel>;
        expect(restored.operationId, 'wl-1');
        expect(restored.attemptNumber, 1);
        expect(restored.items.toList(), const [
          TestModel(id: '1', msg: 'a'),
          TestModel(id: '2', msg: 'b'),
        ]);

        // Still present until markComplete is called.
        expect(await persistence2.getOperations(), hasLength(1));
        await persistence2.markComplete(restored);
        expect(await persistence2.getOperations(), isEmpty);

        await persistence2.close();
      },
    );
  });
}
