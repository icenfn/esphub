import 'package:flutter/material.dart';

import '../data/settings.dart';
import '../l10n.dart';
import 'about_pages.dart';
import 'color_page.dart';
import 'widgets.dart';

/// 需求 4：删掉「高级模式」及其门控；「其他」改名「关于」；
/// 关于再拆成 版本 / 开源许可 / 隐私协议 三条；新增主题色入口。
class SettingsPage extends StatelessWidget {
  final AppSettings settings;
  const SettingsPage({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          SectionCard(
            title: s.t('appearance'),
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.palette_outlined),
                title: Text(s.t('theme_color')),
                subtitle: Text(s.t('theme_color_desc')),
                trailing: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(color: settings.seedColor, shape: BoxShape.circle),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => ColorPage(settings: settings)),
                ),
              ),
              const Divider(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(s.t('theme_mode'), style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
                    const SizedBox(height: 6),
                    SegmentedButton<String>(
                      segments: <ButtonSegment<String>>[
                        ButtonSegment<String>(value: 'system', label: Text(s.t('theme_system')), icon: const Icon(Icons.brightness_auto_rounded)),
                        ButtonSegment<String>(value: 'light', label: Text(s.t('theme_light')), icon: const Icon(Icons.light_mode_rounded)),
                        ButtonSegment<String>(value: 'dark', label: Text(s.t('theme_dark')), icon: const Icon(Icons.dark_mode_rounded)),
                      ],
                      selected: <String>{settings.themeMode},
                      onSelectionChanged: (Set<String> v) => settings.setThemeMode(v.first),
                    ),
                  ],
                ),
              ),
              const Divider(height: 20),
              LabeledRow(
                label: s.t('language'),
                control: OptionDropdown<String>(
                  values: const <String>['zh', 'en'],
                  value: settings.language,
                  label: (String v) => v == 'zh' ? s.t('lang_zh') : s.t('lang_en'),
                  onChanged: settings.setLanguage,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.t('about'),
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined),
                title: Text(s.t('about_version')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const VersionPage())),
              ),
              const Divider(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.article_outlined),
                title: Text(s.t('about_licenses')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LicensesPage())),
              ),
              const Divider(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(s.t('about_privacy')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PrivacyPage())),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
