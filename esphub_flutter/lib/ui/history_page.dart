import 'package:flutter/material.dart';

import '../l10n.dart';
import 'state.dart';
import 'widgets.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final model = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('menu_history')),
        actions: <Widget>[
          if (model.history.isNotEmpty)
            IconButton(onPressed: model.clearHistory, icon: const Icon(Icons.delete_sweep_rounded)),
        ],
      ),
      body: model.history.isEmpty
          ? Center(child: EmptyState(icon: Icons.receipt_long_rounded, text: s.t('history_empty')))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: <Widget>[
                for (final e in model.history)
                  ListTile(
                    leading: Icon(e.ok ? Icons.check_circle_outline : Icons.error_outline,
                        color: e.ok ? Theme.of(context).colorScheme.primary : null),
                    title: Text(e.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${DateTime.fromMillisecondsSinceEpoch(e.at).toString().substring(0, 19)} · ${e.bytes} B'),
                  ),
              ],
            ),
    );
  }
}
