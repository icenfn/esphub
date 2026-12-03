import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../data/settings.dart';
import '../l10n.dart';
import 'device_sheet.dart';
import 'share_util.dart';
import 'state.dart';
import 'widgets.dart';

const List<String> kDumpAddresses = <String>['0x00000000', '0x00008000', '0x00010000', '0x000E0000'];
const List<String> kDumpSizes = <String>['128KB', '256KB', '512KB', '1MB', '2MB', '4MB', '8MB', '16MB', '32MB'];

int _sizeBytes(String s) {
  final n = int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  return s.endsWith('KB') ? n * 1024 : n * 1024 * 1024;
}

class DumpPage extends StatefulWidget {
  const DumpPage({super.key});

  @override
  State<DumpPage> createState() => _DumpPageState();
}

class _DumpPageState extends State<DumpPage> {
  Uint8List? result;
  String? fileName;

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _start() async {
    final s = stringsOf(context);
    final model = AppScope.of(context);
    final st = model.settings;
    if (!model.connected) {
      _toast(s.t('not_connected'));
      return;
    }
    model
      ..setBusy(true)
      ..setProgress(FlashProgress('dump', 0, 1, 0));
    try {
      final addr = int.parse(st.dumpAddress.replaceFirst('0x', ''), radix: 16);
      final data = await model.flasher.readFlash(addr, _sizeBytes(st.dumpSize));
      fileName = 'dump_${st.dumpAddress}_${st.dumpSize}.bin';
      setState(() => result = data);
    } catch (e) {
      _toast('$e');
    }
    model
      ..setBusy(false)
      ..setProgress(null);
  }

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final model = AppScope.of(context);
    final st = model.settings;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: <Widget>[
        SectionCard(
          title: s.t('device'),
          trailing: IconButton(icon: const Icon(Icons.sync_rounded), onPressed: () => model.rescan()),
          children: <Widget>[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.memory_rounded),
              title: Text(model.connected ? (model.selected?.deviceName ?? '') : s.t('device_none')),
              subtitle: Text(model.mac ?? s.t('chip_auto')),
              trailing: TextButton(onPressed: () => showDeviceSheet(context), child: Text(s.t('connect'))),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: s.t('transport'),
          children: <Widget>[
            LabeledRow(
              label: s.t('dump_addr'),
              control: OptionDropdown<String>(
                values: kDumpAddresses,
                value: st.dumpAddress,
                label: (String v) => v,
                onChanged: st.setDumpAddress,
              ),
            ),
            LabeledRow(
              label: s.t('dump_size'),
              control: OptionDropdown<String>(
                values: kDumpSizes,
                value: st.dumpSize,
                label: (String v) => v,
                onChanged: st.setDumpSize,
              ),
            ),
            // 与原版一致：导出页只有高速模式与波特率，没有固件压缩那一行
            LabeledRow(
              label: s.t('chip_model'),
              hint: s.t('chip_auto'),
              control: OptionDropdown<String>(
                values: EspChip.all.map((EspChip c) => c.value).toList(),
                value: st.chip,
                label: (String v) => EspChip.byValue(v).label,
                onChanged: st.setChip,
              ),
            ),
            LabeledRow(
              label: s.t('high_speed'),
              hint: s.t('high_speed_hint'),
              control: Switch(value: st.stubMode, onChanged: (bool v) => st.setStubMode(v)),
            ),
            LabeledRow(
              label: s.t('baud'),
              control: OptionDropdown<int>(
                values: kBaudRates,
                value: st.baudRate,
                label: (int v) => '$v',
                onChanged: st.setBaud,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TipCard(text: s.t('tip_dump'), icon: Icons.info_outline),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: model.busy ? null : _start,
          icon: const Icon(Icons.save_rounded),
          label: Text(s.t('start_dump')),
        ),
        if (result != null) ...<Widget>[
          const SizedBox(height: 12),
          SectionCard(
            title: fileName ?? '',
            children: <Widget>[
              LabeledRow(
                label: '${result!.length} B',
                control: IconButton(
                  icon: const Icon(Icons.ios_share_rounded),
                  onPressed: () => writeAndShare(fileName!, result!),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
