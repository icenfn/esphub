import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';

/// 壁纸取色。
///
/// 这里刻意只用 [DynamicColorPlugin.getAccentColor]（返回 dart:ui 的 Color），
/// 不用 DynamicColorBuilder —— dynamic_color 2.1.0 的 builder 签名已经改成
/// package:material_ui 的 Widget 类型，和 package:flutter/material 混用会报
/// "argument type not assignable"。取不到（Android 12 以下）返回 null，调用方回落。
Future<Color?> wallpaperAccent() async {
  try {
    return await DynamicColorPlugin.getAccentColor();
  } catch (_) {
    return null;
  }
}

ColorScheme schemeFor({required int seedArgb, required Brightness brightness, Color? wallpaper}) =>
    ColorScheme.fromSeed(
      seedColor: wallpaper ?? Color(seedArgb),
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.vibrant,
    );

ThemeData buildTheme(ColorScheme scheme, Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: isDark ? const Color(0xFF0F1412) : const Color(0xFFF7F9F7),
    appBarTheme: AppBarDataToTheme(scheme, isDark),
    cardTheme: CardThemeData(
      elevation: 0,
      color: isDark ? const Color(0xFF1B211D) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      margin: EdgeInsets.zero,
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.4),
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: isDark ? const Color(0xFF242B26) : const Color(0xFFF1F4F1),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: isDark ? const Color(0xFF141A16) : Colors.white,
      indicatorColor: scheme.secondaryContainer,
      labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
      labelTextStyle: WidgetStatePropertyAll<TextStyle>(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurface),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
  );
}

AppBarTheme AppBarDataToTheme(ColorScheme scheme, bool isDark) => AppBarTheme(
      elevation: 0,
      centerTitle: false,
      backgroundColor: isDark ? const Color(0xFF0F1412) : const Color(0xFFF7F9F7),
      surfaceTintColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      titleTextStyle: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    );

/// 顶层主题包装：seedArgb 为常用色/取色器结果，[wallpaper] 非空时优先。
class ESPhubTheme extends StatelessWidget {
  final int seedArgb;
  final Color? wallpaper;
  final Widget child;

  const ESPhubTheme({super.key, required this.seedArgb, this.wallpaper, required this.child});

  static const Color defaultSeed = Color(0xFF22C55E);

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (BuildContext context) {
        final Brightness brightness = WidgetsBinding.instance.platformDispatcher.platformBrightness;
        final ColorScheme scheme = schemeFor(seedArgb: seedArgb, brightness: brightness, wallpaper: wallpaper);
        return Theme(data: buildTheme(scheme, brightness), child: child);
      },
    );
  }
}
