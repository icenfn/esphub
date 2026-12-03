import 'package:flutter/material.dart';

import '../l10n.dart';
import 'widgets.dart';

const String kVersionName = '0.2.0';
const int kVersionCode = 2;

class VersionPage extends StatelessWidget {
  const VersionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('about_version'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          SectionCard(
            title: s.t('app_name'),
            children: <Widget>[
              LabeledRow(label: s.t('version_name'), control: Text(kVersionName)),
              LabeledRow(label: s.t('version_code'), control: Text('$kVersionCode')),
              LabeledRow(label: s.t('version_channel'), control: const Text('github-actions')),
            ],
          ),
        ],
      ),
    );
  }
}

const List<(String, String, String)> kDeps = <(String, String, String)>[
  ('Flutter / Dart SDK', 'BSD-3-Clause', 'Google — framework & toolchain'),
  ('usb-serial-for-android', 'MIT', 'mik3y — CP210x / CH34x / FTDI / PL2303 / CDC'),
  ('shared_preferences', 'BSD-3-Clause', 'Google — local preferences'),
  ('path_provider', 'BSD-3-Clause', 'Google — app private directory'),
  ('dynamic_color', 'BSD-3-Clause', 'Material Foundation — wallpaper accent'),
  ('material_color_utilities', 'Apache-2.0', 'Material Foundation — tonal palettes'),
];

class LicensesPage extends StatelessWidget {
  const LicensesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('about_licenses'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          SectionCard(
            title: s.t('licenses_desc'),
            children: <Widget>[
              for (final d in kDeps)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.article_outlined),
                  title: Text(d.$1),
                  subtitle: Text('${d.$2} · ${d.$3}'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => showLicensePage(context: context, applicationName: s.t('app_name')),
            child: Text(s.t('about_licenses')),
          ),
        ],
      ),
    );
  }
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('privacy_title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          SectionCard(
            title: s.t('privacy_title'),
            children: <Widget>[
              Text(s.t('privacy_body'), style: const TextStyle(height: 1.7, fontSize: 14)),
            ],
          ),
        ],
      ),
    );
  }
}
