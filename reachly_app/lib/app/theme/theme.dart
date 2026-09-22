import 'package:flutter/material.dart';

import 'colors.dart';

/// 主题入口。
///
/// 视觉基准：`design-prototype/src/index.css`（字体 Plus Jakarta Sans，
/// 色板与 design-tokens.json 一致）。
///
/// 字体随包内置（见 pubspec.yaml 的 fonts 段），不依赖运行时网络下载。
class ReachlyTheme {
  const ReachlyTheme._();

  static const String fontFamily = 'PlusJakartaSans';

  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final Color primary = isDark ? ReachlyColors.darkPrimary : ReachlyColors.primary;
    final Color background = isDark ? ReachlyColors.darkBackground : ReachlyColors.background;
    final Color surface = isDark ? ReachlyColors.darkSurface : ReachlyColors.surface;
    final Color ink = isDark ? ReachlyColors.darkInk : ReachlyColors.ink;
    final Color inkSecondary = isDark ? ReachlyColors.darkInkSecondary : ReachlyColors.inkSecondary;

    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: Colors.white,
      secondary: isDark ? ReachlyColors.darkSecondary : ReachlyColors.secondary,
      onSecondary: Colors.white,
      error: isDark ? ReachlyColors.darkDanger : ReachlyColors.danger,
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      surfaceContainerHighest: isDark ? ReachlyColors.darkStroke : ReachlyColors.stroke,
    );

    final TextTheme textTheme = ThemeData(brightness: brightness)
        .textTheme
        .apply(
          fontFamily: fontFamily,
          bodyColor: ink,
          displayColor: ink,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: background,
      textTheme: textTheme.copyWith(
        // 与原型字号阶梯对齐
        displaySmall: textTheme.displaySmall?.copyWith(
          fontSize: 34,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontSize: 15,
          color: ink,
        ),
        bodySmall: textTheme.bodySmall?.copyWith(
          fontSize: 13,
          color: inkSecondary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ReachlyRadius.lg),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(48),
          side: BorderSide(color: isDark ? ReachlyColors.darkStroke : ReachlyColors.stroke),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: isDark ? ReachlyColors.darkStroke : ReachlyColors.stroke,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
