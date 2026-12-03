import 'package:flutter/material.dart';

import '../data/settings.dart';
import '../l10n.dart';
import 'dump_page.dart';
import 'flash_page.dart';
import 'history_page.dart';
import 'monitor_page.dart';
import 'settings_page.dart';
import 'state.dart';
import 'workshop_page.dart';

/// 需求 5：烧录 / 导出 / 监视器合并进可左右滑动的 PageView，并与底部导航双向联动。
class HomeShell extends StatefulWidget {
  final AppSettings settings;
  const HomeShell({super.key, required this.settings});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final PageController _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int i) {
    if (i == _index) return;
    setState(() => _index = i);
    _pages.animateToPage(i, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final model = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('app_name')),
        actions: <Widget>[
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (String v) {
              switch (v) {
                case 'workshop':
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WorkshopPage()));
                case 'history':
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HistoryPage()));
                case 'settings':
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsPage(settings: widget.settings)));
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(value: 'workshop', child: Text(s.t('menu_workshop'))),
              PopupMenuItem<String>(value: 'history', child: Text(s.t('menu_history'))),
              PopupMenuItem<String>(value: 'settings', child: Text(s.t('menu_settings'))),
            ],
          ),
        ],
      ),
      body: PageView(
        controller: _pages,
        onPageChanged: (int i) => setState(() => _index = i),
        children: const <Widget>[FlashPage(), DumpPage(), MonitorPage()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: <NavigationDestination>[
          NavigationDestination(icon: const Icon(Icons.developer_board_rounded), selectedIcon: const Icon(Icons.developer_board_rounded), label: s.t('tab_flash')),
          NavigationDestination(icon: const Icon(Icons.sd_card_rounded), selectedIcon: const Icon(Icons.sd_card_rounded), label: s.t('tab_dump')),
          NavigationDestination(icon: const Icon(Icons.graphic_eq_rounded), selectedIcon: const Icon(Icons.graphic_eq_rounded), label: s.t('tab_monitor')),
        ],
      ),
      floatingActionButton: model.connected
          ? null
          : FloatingActionButton.small(
              heroTag: 'rescan',
              onPressed: () => model.rescan(),
              child: const Icon(Icons.sync_rounded),
            ),
    );
  }
}
