import 'package:flutter/material.dart';

import '../l10n.dart';
import 'widgets.dart';

class WorkshopPage extends StatelessWidget {
  const WorkshopPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.t('workshop'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          TipCard(text: s.t('workshop_desc'), icon: Icons.construction_rounded),
          const SizedBox(height: 12),
          SectionCard(
            title: s.t('workshop'),
            children: <Widget>[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.call_split_rounded),
                title: Text(s.t('ws_bin_split')),
                subtitle: Text(s.t('ws_bin_split_desc')),
              ),
              const Divider(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.merge_type_rounded),
                title: Text(s.t('ws_bin_merge')),
                subtitle: Text(s.t('ws_bin_merge_desc')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
