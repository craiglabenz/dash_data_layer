import 'package:una/una.dart';

/// Centralized `pkg:una` theme for Arcade Vault with uniform soft rounded
/// corners (6px for controls/chips/badges/inputs, 8px for cards/dialogs/alerts,
/// no sharp 0px corners and no pill shapes).
abstract final class ArcadeVaultTheme {
  static final StyleTokens style = StyleTokens.crisp.copyWith(
    radius: 6,
    radiusScale: const RadiusScale(
      sm: 1.0, // 6px
      lg: 1.333, // 8px
      xl: 1.333, // 8px
      xl2: 1.333, // 8px
      xl3: 1.333, // 8px
      xl4: 1.333, // 8px
    ),
    surfaceRadiusCap: 8,
    buttonRadius: RadiusToken.md,
    iconButtonRadius: RadiusToken.md,
    cardRadius: RadiusToken.lg,
    dialogRadius: RadiusToken.lg,
    popoverRadius: RadiusToken.md,
    tooltipRadius: RadiusToken.md,
    alertRadius: RadiusToken.lg,
    chipRadius: RadiusToken.md,
    badgeRadius: RadiusToken.sm,
    tabsListRadius: RadiusToken.md,
    tabRadius: RadiusToken.sm,
    itemRadius: RadiusToken.sm,
    textareaRadius: RadiusToken.md,
  );

  static final UnaThemeData light = UnaThemeData(
    style: style,
    colorScheme: ColorSchemes.iris.light,
  );

  static final UnaThemeData dark = UnaThemeData(
    style: style,
    colorScheme: ColorSchemes.iris.dark,
  );
}
