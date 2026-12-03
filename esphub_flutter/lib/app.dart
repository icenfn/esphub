import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/scheduler.dart';

import 'data/settings.dart';
import 'l10n.dart';
import 'ui/shell.dart';
import 'ui/state.dart';
import 'ui/theme.dart';

class ESPhubApp extends StatefulWidget {
  final AppSettings settings;
  const ESPhubApp({super.key, required this.settings});

  @override
  State<ESPhubApp> createState() => _ESPhubAppState();
}

class _ESPhubAppState extends State<ESPhubApp> {
  late final AppModel model = AppModel(widget.settings);
  Color? _wallpaper;

  @override
  void initState() {
    super.initState();
    widget.settings.addListener(_syncWallpaper);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      model.rescan();
      _syncWallpaper();
    });
  }

  @override
  void dispose() {
    widget.settings.removeListener(_syncWallpaper);
    super.dispose();
  }

  /// 只有选择"跟随壁纸"时才请求系统强调色；取不到就保持 null（自动回落）。
  void _syncWallpaper() {
    if (widget.settings.seedSource != SeedSource.wallpaper) {
      if (_wallpaper != null && mounted) setState(() => _wallpaper = null);
      return;
    }
    wallpaperAccent().then((Color? c) {
      if (mounted && c != _wallpaper) setState(() => _wallpaper = c);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.settings;
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[st, model]),
      builder: (BuildContext context, Widget? child) => AppScope(
        model: model,
        child: MaterialApp(
          title: 'ESPhub',
          debugShowCheckedModeBanner: false,
          locale: st.language == 'system' ? null : Locale(st.language),
          supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            StringsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildTheme(
            schemeFor(seedArgb: st.seedArgb, brightness: Brightness.light, wallpaper: _wallpaper),
            Brightness.light,
          ),
          darkTheme: buildTheme(
            schemeFor(seedArgb: st.seedArgb, brightness: Brightness.dark, wallpaper: _wallpaper),
            Brightness.dark,
          ),
          themeMode: switch (st.themeMode) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          home: HomeShell(settings: st),
        ),
      ),
    );
  }
}
