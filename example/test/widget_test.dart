import 'dart:io';

import 'package:data_layer/data_layer.dart';
import 'package:example/data/game_repository.dart';
import 'package:example/data/log_store.dart';
import 'package:example/main.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/theme.dart';
import 'package:example/ui/widgets/code_preview_panel.dart';
import 'package:example/widgetbook.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  late Directory tempDir;
  late OperationLogStore logStore;
  late GameRepository repository;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('arcade_vault_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(10)) {
      Hive.registerAdapter(VideoGameAdapter());
    }
    logStore = OperationLogStore()..attachToRootLogger();
    repository = GameRepository.create(
      hiveInit: Future.value(),
      logStore: logStore,
    );
    await repository.initializeAndSeed();
  });

  tearDown(() async {
    await repository.disposeResources();
    logStore.dispose();
    await Hive.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('loads from simulated server into Local Hive cache', () async {
    expect(await repository.inspectHiveCache(), isEmpty);
    expect(await repository.inspectServerDatabase(), hasLength(24));

    final (page1, isStale) = await repository.fetchGames(
      details: RequestDetails(
        requestType: RequestType.global,
        pagination: Pagination.page(1, pageSize: 6),
      ),
    );
    expect(page1, hasLength(6));
    expect(isStale, isFalse);
    expect(await repository.inspectHiveCache(), hasLength(6));
  });

  test(
    'server-only record does not appear in local cache until fetched',
    () async {
      await repository.serverSource.addServerOnlyRecord(
        const VideoGame(
          id: 'game-99',
          title: 'Hollow Knight: Silksong',
          genre: GameGenre.indie,
          platform: GamePlatform.pc,
          releaseYear: 2026,
          rating: 99,
          studio: 'Team Cherry',
        ),
      );

      expect(await repository.inspectServerDatabase(), hasLength(25));
      expect(await repository.inspectHiveCache(), isEmpty);

      final (fetched, isStale) = await repository.fetchGameById(
        'game-99',
        details: RequestDetails(requestType: RequestType.global),
      );
      expect(fetched?.title, 'Hollow Knight: Silksong');
      expect(isStale, isFalse);
      expect(await repository.inspectHiveCache(), hasLength(1));
    },
  );

  test(
    'offline write is queued and automatically replayed when toggled online',
    () async {
      repository.connectivityService.setOnline(false);

      final result = await repository.saveGame(
        const VideoGame(
          id: 'game-offline-1',
          title: 'Offline Quest',
          genre: GameGenre.rpg,
          platform: GamePlatform.switchConsole,
          releaseYear: 2026,
          rating: 92,
          studio: 'Retry Soft',
        ),
      );
      expect(result, isNull);
      expect(repository.retryPolicy.pendingOperations, hasLength(1));

      // Toggle back online and allow replay to complete.
      repository.connectivityService.setOnline(true);
      await Future<void>.delayed(const Duration(milliseconds: 500));

      final serverGames = await repository.inspectServerDatabase();
      expect(serverGames.any((g) => g.id == 'game-offline-1'), isTrue);
      expect(repository.retryPolicy.pendingOperations, isEmpty);
      expect(
        logStore.entries.any((e) => e.category == LogCategory.retry),
        isTrue,
      );
    },
  );

  test(
    'offline write is automatically replayed after page reload when app '
    'starts online (without toggling connectivity)',
    () async {
      repository.connectivityService.setOnline(false);

      final result = await repository.saveGame(
        const VideoGame(
          id: 'game-reload-retry',
          title: 'Reload Auto-Retry Quest',
          genre: GameGenre.rpg,
          platform: GamePlatform.pc,
          releaseYear: 2026,
          rating: 95,
          studio: 'Hive Retry Soft',
        ),
      );
      expect(result, isNull);
      expect(repository.retryPolicy.pendingOperations, hasLength(1));

      // Simulate page reload: dispose old repo and create a fresh one (which
      // starts online by default, without manually toggling connectivity).
      await repository.disposeResources();
      repository = GameRepository.create(
        hiveInit: Future.value(),
        logStore: logStore,
      );
      await repository.initializeAndSeed();

      // Wait for automatic reconnect replay + simulated server latency.
      await Future<void>.delayed(const Duration(milliseconds: 500));

      final serverGames = await repository.inspectServerDatabase();
      expect(serverGames.any((g) => g.id == 'game-reload-retry'), isTrue);
      expect(repository.retryPolicy.pendingOperations, isEmpty);
      expect(
        logStore.entries.any(
          (e) =>
              e.category == LogCategory.retry &&
              e.title.contains('Completed & cleared retry'),
        ),
        isTrue,
      );
    },
  );

  test('lowercase title contains search works across both sources', () async {
    // Server search works immediately across all 24 seeded games.
    final serverMatches = await repository.serverSource.searchByTitle('MaRiO');
    expect(serverMatches, hasLength(2));
    expect(
      serverMatches.map((g) => g.title),
      containsAll(['Super Mario Odyssey', 'Super Mario World']),
    );

    // Fetch via Repository with GameFilter(titleQuery: ...) to populate Hive.
    final (fetched, _) = await repository.fetchGames(
      details: RequestDetails(
        requestType: RequestType.global,
        filter: const GameFilter(titleQuery: 'ZELDA'),
      ),
    );
    expect(fetched, hasLength(1));
    expect(fetched.first.title, 'The Legend of Zelda: Breath of the Wild');

    // Now Local Hive matches lowercase contains.
    expect(await repository.hiveSource.searchByTitle('breath'), hasLength(1));
    expect(await repository.hiveSource.searchByTitle('mario'), isEmpty);
  });

  test('server-side edit makes local cache stale until refreshed', () async {
    // Populate local cache with game-01 (default 5-minute TTL).
    final (initial, _) = await repository.fetchGameById(
      'game-01',
      details: RequestDetails(
        requestType: RequestType.global,
        ttl: GameRepository.defaultCacheTtl,
      ),
    );
    expect(initial?.rating, 97);
    expect(
      repository.hiveTtlEntries['game-01']?.ttl,
      const Duration(minutes: 5),
    );

    // Modify directly on server (simulating another client).
    await repository.serverSource.updateServerOnlyRecord(
      initial!.copyWith(rating: 100, title: 'Zelda: Breath of the Wild GOTY'),
    );

    // Local cache still holds the stale version.
    final (cached, _) = await repository.fetchGameById(
      'game-01',
      details: RequestDetails(requestType: RequestType.global),
    );
    expect(cached?.rating, 97);

    // RequestType.refresh fetches the updated record and refreshes L1/L2.
    final (refreshed, _) = await repository.fetchGameById(
      'game-01',
      details: RequestDetails(requestType: RequestType.refresh),
    );
    expect(refreshed?.rating, 100);
    expect(refreshed?.title, 'Zelda: Breath of the Wild GOTY');
  });

  test(
    'simulated server persists across reload without re-seeding, and Reset '
    'nukes everything and re-seeds fixtures',
    () async {
      // Add a custom server-only game and delete an existing fixture.
      await repository.serverSource.addServerOnlyRecord(
        const VideoGame(
          id: 'game-persisted',
          title: 'Persisted Across Reload',
          genre: GameGenre.indie,
          platform: GamePlatform.pc,
          releaseYear: 2026,
          rating: 95,
          studio: 'Hive Studio',
        ),
      );
      await repository.fetchGameById(
        'game-01',
        details: RequestDetails(requestType: RequestType.global),
      );
      expect(await repository.inspectServerDatabase(), hasLength(25));
      expect(await repository.inspectHiveCache(), hasLength(1));

      // Simulate a page reload by creating a fresh GameRepository pointing to
      // the same Hive storage.
      await repository.disposeResources();
      repository = GameRepository.create(
        hiveInit: Future.value(),
        logStore: logStore,
      );
      await repository.initializeAndSeed();

      // Server data persisted and fixtures were NOT overwritten/duplicated.
      final afterReload = await repository.inspectServerDatabase();
      expect(afterReload, hasLength(25));
      expect(afterReload.any((g) => g.id == 'game-persisted'), isTrue);

      // L2 Hive persisted item and its TTL entry survived the reload!
      final hiveAfterReload = await repository.inspectHiveCache();
      expect(hiveAfterReload, hasLength(1));
      expect(repository.hiveTtlEntries['game-01']?.expiresAt, isNotNull);

      // Reset nukes local Hive and Server DB and re-runs the 24 fixtures cleanly.
      await repository.resetAllData();
      expect(await repository.inspectHiveCache(), isEmpty);
      final afterReset = await repository.inspectServerDatabase();
      expect(afterReset, hasLength(24));
      expect(afterReset.any((g) => g.id == 'game-persisted'), isFalse);
    },
  );

  group('buildGetItemsCode & highlightDartCode', () {
    test(
      'minimal call with no TTL and default requestType omits RequestDetails',
      () {
        final code = buildGetItemsCode(RequestDetails());
        expect(code, 'final games = await gameRepository.getItems();');
      },
    );

    test('default 5m TTL emits const Duration(minutes: 5)', () {
      final code = buildGetItemsCode(
        RequestDetails(ttl: const Duration(minutes: 5)),
      );
      expect(
        code,
        'final games = await gameRepository.getItems(\n'
        '  details: RequestDetails(\n'
        '    ttl: const Duration(minutes: 5),\n'
        '  ),\n'
        ');',
      );
    });

    test(
      'allowExpired switches to getItemsAllowExpired and tuple destructuring',
      () {
        final code = buildGetItemsCode(RequestDetails(allowExpired: true));
        expect(
          code,
          'final (games, isStale) = await gameRepository.getItemsAllowExpired();',
        );
      },
    );

    test('full query uses Dart 3.10 dot-shorthand and escapes strings', () {
      final code = buildGetItemsCode(
        RequestDetails(
          requestType: .refresh,
          filter: const GameFilter(
            titleQuery: "Link's \$Quest",
            genre: .rpg,
            platform: .switchConsole,
          ),
          pagination: Pagination.page(2, pageSize: 6),
          ttl: const Duration(seconds: 30),
          allowExpired: true,
        ),
      );
      expect(
        code,
        'final (games, isStale) = await gameRepository.getItemsAllowExpired(\n'
        '  details: RequestDetails(\n'
        '    requestType: .refresh,\n'
        '    filter: const GameFilter(\n'
        "      titleQuery: 'Link\\'s \\\$Quest',\n"
        '      genre: .rpg,\n'
        '      platform: .switchConsole,\n'
        '    ),\n'
        '    pagination: Pagination.page(2, pageSize: 6),\n'
        '    ttl: const Duration(seconds: 30),\n'
        '  ),\n'
        ');',
      );
    });

    test('allLocal omits pagination even if present on RequestDetails', () {
      final code = buildGetItemsCode(
        RequestDetails(
          requestType: .allLocal,
          filter: const GameFilter(titleQuery: 'mario'),
          pagination: Pagination.page(1, pageSize: 6),
          ttl: const Duration(minutes: 5),
        ),
      );
      expect(code, contains('requestType: .allLocal,'));
      expect(code, contains("titleQuery: 'mario',"));
      expect(code, isNot(contains('pagination:')));
    });

    test('highlightDartCode preserves exact source text', () {
      final code = buildGetItemsCode(
        RequestDetails(
          requestType: .local,
          filter: const GameFilter(titleQuery: 'zelda', genre: .rpg),
          pagination: Pagination.page(1, pageSize: 6),
          ttl: const Duration(seconds: 45),
          allowExpired: true,
        ),
      );
      final span = highlightDartCode(code, ArcadeVaultTheme.light);
      expect(span.toPlainText(), code);
      expect(span.children, isNotEmpty);
    });
  });

  testWidgets(
    'renders all ExplorerPage tabs at 1920x1080 with zero layout errors',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ArcadeVaultApp(repository: repository, logStore: logStore),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Verify Client App tab at 1920x1080
      expect(find.text('Arcade Vault · Dash Data Layer'), findsOneWidget);
      expect(find.text('Client App'), findsOneWidget);
      expect(find.text('Local Cache'), findsOneWidget);
      expect(find.text('Server DB'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      expect(find.text('Search by Title'), findsOneWidget);
      expect(find.text('5m (default)'), findsOneWidget);
      expect(
        find.text('Save a New Game via Client (Repository.setItem)'),
        findsOneWidget,
      );
      expect(find.text('Save via Client'), findsOneWidget);
      expect(find.text('Live Dart Code'), findsOneWidget);
      expect(find.text('getItems'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Toggle allowExpired and verify live Dart code switches to getItemsAllowExpired
      await tester.tap(find.text('allowExpired'));
      await tester.pump();
      expect(find.text('getItemsAllowExpired'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Drag both horizontal sidebar handle and vertical split handle
      await tester.drag(
        find.byKey(const ValueKey('sidebar-horizontal-resize-handle')),
        const Offset(-120, 0),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.drag(
        find.byKey(const ValueKey('sidebar-vertical-resize-handle')),
        const Offset(0, 100),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Collapse and re-expand both sidebar collapsible containers with zero errors
      await tester.tap(find.text('Live Dart Code'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.textContaining('Operation & Retry Log'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Live Dart Code'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.textContaining('Operation & Retry Log'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      // Switch to Local Cache Source Viewer tab at 1920x1080
      await tester.tap(find.text('Local Cache'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Local Cache (HiveSource)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Simulated Server Source Viewer tab at 1920x1080
      await tester.tap(find.text('Server DB'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.text('Simulated Server (Hive-backed Remote)'),
        findsOneWidget,
      );
      expect(
        find.text('Simulate Another Client Adding a Server Record'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Unmount widget tree so ExplorerPage's periodic TTL timer is disposed.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'renders ArcadeVaultWidgetbook at 1920x1080 with zero layout errors',
    (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const ArcadeVaultWidgetbook());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
