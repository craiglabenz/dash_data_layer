import 'package:example/data/game_repository.dart';
import 'package:example/data/log_store.dart';
import 'package:example/models/video_game.dart';
import 'package:example/ui/explorer_page.dart';
import 'package:flutter/material.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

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

  ThemeData _buildTheme(Brightness brightness) {
    final radius = BorderRadius.circular(4);
    final shape = RoundedRectangleBorder(borderRadius: radius);
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: Colors.indigo,
      brightness: brightness,
      cardTheme: CardThemeData(shape: shape),
      dialogTheme: DialogThemeData(shape: shape),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: radius),
        enabledBorder: OutlineInputBorder(borderRadius: radius),
        focusedBorder: OutlineInputBorder(borderRadius: radius),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: shape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: shape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arcade Vault · dash_data_layer Explorer',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: ExplorerPage(
        repository: repository,
        logStore: logStore,
      ),
    );
  }
}
