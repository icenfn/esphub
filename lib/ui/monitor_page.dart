import 'dart:async';

import 'package:flutter/material.dart';

import '../core/monitor.dart';
import '../core/models.dart';
import '../l10n.dart';
import 'state.dart';
import 'widgets.dart';

class MonitorPage extends StatefulWidget {
  const MonitorPage({super.key});

  @override
  State<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends State<MonitorPage> {
  final MonitorSession _session = MonitorSession();
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  StreamSubscription<String>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    _session.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final model = AppScope.of(context);
    if (_session.isRunning) {
      await _sub?.cancel();
      await _session.stop();
    } else {
      if (!model.connected) return;
      _sub = _session.onLine.listen((String _) {
        if (mounted) setState(() {});
      });
      await _session.start(model.settings.baudRate);
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final model = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SectionCard(
            title: s.t('baud'),
            children: <Widget>[
              LabeledRow(
                label: '${model.settings.baudRate}',
                hint: '${_session.receivedBytes} B',
                control: OptionDropdown<int>(
                  values: kBaudRates,
                  value: model.settings.baudRate,
                  label: (int v) => '$v',
                  onChanged: (int v) {
                    model.settings.setBaud(v);
                    setState(() {});
                  },
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: model.connected ? _toggle : null,
                      icon: Icon(_session.isRunning ? Icons.stop_circle_outlined : Icons.play_circle_fill_rounded),
                      label: Text(_session.isRunning ? s.t('cancel') : s.t('tab_monitor')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => setState(_session.clear),
                    icon: const Icon(Icons.delete_sweep_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
            ),
            child: _session.lines.isEmpty
                ? EmptyState(icon: Icons.terminal_rounded, text: s.t('tab_monitor'))
                : ListView.builder(
                    controller: _scroll,
                    itemCount: _session.lines.length,
                    itemBuilder: (BuildContext context, int i) => SelectableText(
                      _session.lines[i],
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.5),
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _input,
                  onSubmitted: (String v) {
                    if (v.isNotEmpty) _session.send('$v\n');
                    _input.clear();
                  },
                  decoration: InputDecoration(hintText: s.t('tab_monitor')),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(onPressed: () => _session.send('${_input.text}\n'), icon: const Icon(Icons.send_rounded)),
            ],
          ),
        ),
      ],
    );
  }
}
