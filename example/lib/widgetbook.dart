import 'package:example/ui/theme.dart';
import 'package:example/widgetbook.directories.g.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

void main() {
  runApp(const ArcadeVaultWidgetbook());
}

@widgetbook.App()
class ArcadeVaultWidgetbook extends StatelessWidget {
  const ArcadeVaultWidgetbook({super.key});

  @override
  Widget build(BuildContext context) {
    return Widgetbook(
      directories: directories,
      appBuilder: (context, child) => UnaApp(
        debugShowCheckedModeBanner: false,
        theme: ArcadeVaultTheme.light,
        darkTheme: ArcadeVaultTheme.dark,
        home: UnaScaffold(body: child),
      ),
      addons: [
        ThemeAddon<UnaThemeData>(
          themes: [
            WidgetbookTheme(
              name: 'Una Iris Light',
              data: ArcadeVaultTheme.light,
            ),
            WidgetbookTheme(
              name: 'Una Iris Dark',
              data: ArcadeVaultTheme.dark,
            ),
          ],
          themeBuilder: (context, theme, child) => UnaTheme(
            data: theme,
            child: ColoredBox(
              color: theme.colorScheme.background,
              child: child,
            ),
          ),
        ),
        ViewportAddon([
          Viewports.none,
          const ViewportData(
            name: 'Desktop 1920x1080',
            width: 1920,
            height: 1080,
            pixelRatio: 1,
            platform: TargetPlatform.macOS,
          ),
          const ViewportData(
            name: 'Laptop 1280x800',
            width: 1280,
            height: 800,
            pixelRatio: 1,
            platform: TargetPlatform.macOS,
          ),
          IosViewports.iPhone13,
        ]),
      ],
    );
  }
}
