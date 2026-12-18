import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:logging/logging.dart';
import 'package:mocktail/mocktail.dart';
import 'package:test/test.dart';

import '../models/test_model.dart';

class MockSource extends Mock implements Source<TestModel> {}

class MockRetryPolicy extends Mock implements RetryPolicy<TestModel> {}

void main() {
  late SourceList<TestModel> sourceList;
  late StreamController<Operation<TestModel>> retryController;

  final readOperation = ReadOperation<TestModel>(
    operationId: '1',
    itemId: 'item-id',
    createdAt: DateTime.now(),
    details: RequestDetails(),
  );

  group('SourceList', () {
    final source = MockSource();
    final retryPolicy = MockRetryPolicy();

    setUpAll(() {
      registerFallbackValue(readOperation);
    });

    setUp(() {
      registerFallbackValue(SourceOperationType.getById);
      when(() => source.hasBindings).thenReturn(true);
      when(() => source.sourceType).thenReturn(.remote);
      when(() => source.supports(any())).thenReturn(true);

      retryController = StreamController<Operation<TestModel>>.broadcast();
      when(
        retryPolicy.onRetryOperation,
      ).thenAnswer((_) => retryController.stream);
      when(() => retryPolicy.markComplete(any())).thenAnswer((_) async {});
      when(retryPolicy.close).thenAnswer((_) async {});

      sourceList = SourceList<TestModel>(
        bindings: TestModel.bindings,
        sources: [source],
        retryPolicy: retryPolicy,
      );
    });

    test('should reinvoke emitted failed operations', () async {
      final retryOperation = readOperation.retry<ReadOperation<TestModel>>();
      retryController.add(retryOperation);
      when(
        () => source.getById(retryOperation),
      ).thenAnswer(
        (_) async => ReadSuccess<TestModel>(
          const TestModel(id: 'abc'),
          details: RequestDetails(),
        ),
      );

      // Let the stream flush.
      await Future<void>.delayed(const Duration(milliseconds: 10));

      verify(() => source.getById(retryOperation)).called(1);
    });
  });

  group('SourceList', () {
    final source = MockSource();
    final retryPolicy = MockRetryPolicy();

    setUpAll(() {
      registerFallbackValue(readOperation);
    });

    setUpAll(() {
      registerFallbackValue(readOperation);
      registerFallbackValue(FailureReason.connectivity);
      registerFallbackValue(FailureReason.serverError);
      registerFallbackValue(FailureReason.badRequest);
      registerFallbackValue(
        SendMessageOperation<TestModel>(
          operationId: 'msg-fallback',
          message: const {'text': 'hi'},
          details: RequestDetails(),
          createdAt: DateTime.now(),
        ),
      );
    });

    setUp(() {
      when(() => source.hasBindings).thenReturn(true);
      when(() => source.sourceType).thenReturn(.remote);
      when(() => source.supports(any())).thenReturn(true);

      retryController = StreamController<Operation<TestModel>>.broadcast();
      when(
        retryPolicy.onRetryOperation,
      ).thenAnswer((_) => retryController.stream);
      when(() => retryPolicy.markComplete(any())).thenAnswer((_) async {});
      when(retryPolicy.close).thenAnswer((_) async {});

      sourceList = SourceList<TestModel>(
        bindings: TestModel.bindings,
        sources: [source],
        retryPolicy: retryPolicy,
      );
    });

    test(
      'should retry on connectivity failure '
      '(not handled by connectivity service)',
      () async {
        // The read fails
        when(() => source.getById(readOperation)).thenAnswer(
          (_) async =>
              const ReadFailure<TestModel>(.connectivity, 'does not matter'),
        );
        when(
          () => retryPolicy.shouldRetry(readOperation, .connectivity),
        ).thenReturn(true);

        when(
          () =>
              retryPolicy.storeOperationForRetry(readOperation, .connectivity),
        ).thenAnswer((_) async {});

        final result = await sourceList.getById(readOperation);
        expect(
          result,
          const ReadFailure<TestModel>(.connectivity, 'does not matter'),
        );

        verify(
          () =>
              retryPolicy.storeOperationForRetry(readOperation, .connectivity),
        ).called(1);
      },
    );

    test(
      'should retry on serverError failure',
      () async {
        // The read fails
        when(() => source.getById(readOperation)).thenAnswer(
          (_) async =>
              const ReadFailure<TestModel>(.serverError, 'does not matter'),
        );
        when(
          () => retryPolicy.shouldRetry(readOperation, .serverError),
        ).thenReturn(true);

        when(
          () => retryPolicy.storeOperationForRetry(readOperation, .serverError),
        ).thenAnswer((_) async {});

        final result = await sourceList.getById(readOperation);
        expect(
          result,
          const ReadFailure<TestModel>(.serverError, 'does not matter'),
        );

        verify(
          () => retryPolicy.storeOperationForRetry(readOperation, .serverError),
        ).called(1);
      },
    );

    test(
      'should not retry on badRequest failure',
      () async {
        // The read fails
        when(() => source.getById(readOperation)).thenAnswer(
          (_) async =>
              const ReadFailure<TestModel>(.badRequest, 'does not matter'),
        );
        when(
          () => retryPolicy.shouldRetry(readOperation, .badRequest),
        ).thenReturn(false);

        when(
          () => retryPolicy.storeOperationForRetry(readOperation, .badRequest),
        ).thenAnswer((_) async {});

        final result = await sourceList.getById(readOperation);
        expect(
          result,
          const ReadFailure<TestModel>(.badRequest, 'does not matter'),
        );

        verifyNever(
          () => retryPolicy.storeOperationForRetry(any(), any()),
        );
      },
    );

    test(
      'offline NoConnectivityException respects shouldRetry=false',
      () async {
        final connectivity = FakeConnectivityService(false);
        final localSourceList = SourceList<TestModel>(
          bindings: TestModel.bindings,
          sources: [source],
          retryPolicy: retryPolicy,
          connectivityService: connectivity,
        );
        final noRetryOp = ReadOperation<TestModel>(
          operationId: 'no-retry',
          itemId: 'item-id',
          createdAt: DateTime.now(),
          details: RequestDetails(shouldRetry: false),
        );
        when(
          () => retryPolicy.shouldRetry(noRetryOp, .connectivity),
        ).thenReturn(false);

        final result = await localSourceList.getById(noRetryOp);
        expect(result, isA<ReadFailure<TestModel>>());
        verifyNever(
          () => retryPolicy.storeOperationForRetry(any(), any()),
        );

        await localSourceList.close();
        connectivity.dispose();
      },
    );

    test(
      'offline writes are still stored when allowExpiredByDefault is true',
      () async {
        final connectivity = FakeConnectivityService(false);
        final localSourceList = SourceList<TestModel>(
          bindings: TestModel.bindings,
          sources: [source],
          retryPolicy: retryPolicy,
          connectivityService: connectivity,
          allowExpiredByDefault: true,
        );
        final writeOp = WriteOperation<TestModel>(
          operationId: 'w-offline',
          item: const TestModel(id: '1', msg: 'offline'),
          createdAt: DateTime.now(),
          details: RequestDetails(),
        );
        when(
          () => retryPolicy.shouldRetry(writeOp, .connectivity),
        ).thenReturn(true);
        when(
          () => retryPolicy.storeOperationForRetry(writeOp, .connectivity),
        ).thenAnswer((_) async {});

        final result = await localSourceList.setItem(writeOp);
        expect(result, isA<WriteFailure<TestModel>>());
        verify(
          () => retryPolicy.storeOperationForRetry(writeOp, .connectivity),
        ).called(1);

        await localSourceList.close();
        connectivity.dispose();
      },
    );

    test('sendMessage serverError failure is stored for retry', () async {
      final msgSource = _MockMessageSource();
      when(() => msgSource.hasBindings).thenReturn(true);
      when(() => msgSource.sourceType).thenReturn(.remote);
      when(() => msgSource.supports(any())).thenReturn(true);

      final localSourceList = SourceList<TestModel>(
        bindings: TestModel.bindings,
        sources: [msgSource],
        retryPolicy: retryPolicy,
      );
      final msgOp = SendMessageOperation<TestModel>(
        operationId: 'msg-1',
        message: const {'text': 'hello'},
        createdAt: DateTime.now(),
        details: RequestDetails(),
      );
      when(() => msgSource.sendMessage(msgOp)).thenAnswer(
        (_) async =>
            const WriteFailure<TestModel?>(.serverError, 'server down'),
      );
      when(
        () => retryPolicy.shouldRetry(msgOp, .serverError),
      ).thenReturn(true);
      when(
        () => retryPolicy.storeOperationForRetry(msgOp, .serverError),
      ).thenAnswer((_) async {});

      final result = await localSourceList.sendMessage(msgOp);
      expect(result, isA<WriteFailure<TestModel?>>());
      verify(
        () => retryPolicy.storeOperationForRetry(msgOp, .serverError),
      ).called(1);

      await localSourceList.close();
    });

    test(
      'onReconnected replays operations sequentially in createdAt order',
      () async {
        final connectivity = FakeConnectivityService(false);
        final callOrder = <String>[];
        final firstCompleter = Completer<void>();

        final opLater = WriteOperation<TestModel>(
          operationId: 'op-2',
          item: const TestModel(id: '1', msg: 'second'),
          createdAt: DateTime(2026, 1, 1, 12, 0, 2),
          details: RequestDetails(),
        );
        final opEarlier = WriteOperation<TestModel>(
          operationId: 'op-1',
          item: const TestModel(id: '1', msg: 'first'),
          createdAt: DateTime(2026, 1, 1, 12, 0, 1),
          details: RequestDetails(),
        );

        when(
          retryPolicy.onReconnected,
        ).thenAnswer((_) async => [opLater, opEarlier]);
        when(() => source.setItem(opEarlier)).thenAnswer((_) async {
          callOrder.add('op-1-start');
          await firstCompleter.future;
          callOrder.add('op-1-end');
          return WriteSuccess<TestModel>(
            opEarlier.item,
            details: RequestDetails(),
          );
        });
        when(() => source.setItem(opLater)).thenAnswer((_) async {
          callOrder.add('op-2');
          return WriteSuccess<TestModel>(
            opLater.item,
            details: RequestDetails(),
          );
        });

        final localSourceList = SourceList<TestModel>(
          bindings: TestModel.bindings,
          sources: [source],
          retryPolicy: retryPolicy,
          connectivityService: connectivity,
        );

        connectivity.setConnectivity(true);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(callOrder, ['op-1-start']);

        firstCompleter.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(callOrder, ['op-1-start', 'op-1-end', 'op-2']);
        verify(() => retryPolicy.markComplete(opEarlier)).called(1);
        verify(() => retryPolicy.markComplete(opLater)).called(1);

        await localSourceList.close();
        connectivity.dispose();
      },
    );

    test(
      'does not log Unhandled result warning for successful results',
      () async {
        final warnings = <LogRecord>[];
        final sub = Logger.root.onRecord.listen((r) {
          if (r.level >= Level.WARNING) warnings.add(r);
        });
        addTearDown(sub.cancel);

        when(() => source.getById(readOperation)).thenAnswer(
          (_) async => ReadSuccess<TestModel>(
            const TestModel(id: 'item-id'),
            details: RequestDetails(),
          ),
        );

        final result = await sourceList.getById(readOperation);
        expect(result, isA<ReadSuccess<TestModel>>());
        expect(warnings, isEmpty);
      },
    );
  });
}

class _MockMessageSource extends Mock
    implements Source<TestModel>, MessageWriteMixin<TestModel> {}
