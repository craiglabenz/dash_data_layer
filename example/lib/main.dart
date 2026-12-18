import 'package:example/data/game_repository.dart';
import 'package:example/data/log_store.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/explorer_page.dart';
import 'package:example/ui/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:una/una.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final logStore = OperationLogStore()..attachToRootLogger();

  final hiveInit = Hive.initFlutter().then((_) {
    if (!Hive.isAdapterRegistered(10)) {
      Hive.registerAdapter(VideoGameAdapter());
    }
    logStore.log(
      LogCategory.source,
      'Hive initialized & VideoGameAdapter registered',
    );
  });

  final repository = GameRepository.create(
    hiveInit: hiveInit,
    logStore: logStore,
  );

  runApp(ArcadeVaultApp(repository: repository, logStore: logStore));
}

class ArcadeVaultApp extends StatelessWidget {
  const ArcadeVaultApp({
    super.key,
    required this.repository,
    required this.logStore,
  });

  final GameRepository repository;
  final OperationLogStore logStore;

  @override
  Widget build(BuildContext context) {
    return UnaApp(
      title: 'Arcade Vault · Dash Data Layer Explorer',
      debugShowCheckedModeBanner: false,
      themeMode: UnaThemeMode.system,
      theme: ArcadeVaultTheme.light,
      darkTheme: ArcadeVaultTheme.dark,
      home: ExplorerPage(
        repository: repository,
        logStore: logStore,
      ),
    );
  }
}
