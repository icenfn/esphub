import 'package:flutter/material.dart';

import '../core/file_picker_lite.dart';
import '../core/firmware.dart';
import '../core/models.dart';
import '../data/settings.dart';
import '../l10n.dart';
import 'device_sheet.dart';
import 'state.dart';
import 'widgets.dart';

class FlashPage extends StatefulWidget {
  const FlashPage({super.key});

  @override
  State<FlashPage> createState() => _FlashPageState();
}

class _FlashPageState extends State<FlashPage> {
  final List<FirmwareFile> files = <FirmwareFile>[];

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _addFiles() async {
    final s = stringsOf(context);
    final List<PickedFile> picked;
    try {
      picked = await PlatformFiles.instance.pickFiles();
    } catch (e) {
      _toast('$e');
      return;
    }
    if (picked.isEmpty) {
      _toast(s.t('error_no_file_selected'));
      return;
    }
    final added = picked
        .map((PickedFile f) => FirmwareFile(
              name: f.name,
              bytes: f.bytes,
              address: FirmwareParser.defaultAddress(FirmwareParser.detectKind(f.bytes)),
              kind: FirmwareParser.detectKind(f.bytes),
            ))
        .toList();
    setState(() => files.addAll(added));
  }

  Future<void> _start() async {
    final s = stringsOf(context);
    final st = AppScope.of(context).settings;
    final model = AppScope.of(context);
    if (!model.connected) {
      _toast(s.t('not_connected'));
      return;
    }
    if (files.isEmpty) {
      _toast(s.t('error_no_file_selected'));
      return;
    }
    model
      ..setBusy(true)
      ..resetCancel()
      ..setProgress(const FlashProgress('write', 0, 1, 0));
    final cfg = FlashConfig(
      baudRate: st.baudRate,
      chip: st.chip,
      flashFreq: st.flashFreq,
      flashMode: st.flashMode,
      flashSize: st.flashSize,
      eraseFirst: st.eraseFirst,
      resetAfter: st.resetAfter,
      stub: st.stubMode,
      compress: st.compress,
    );
    final targets = files.map((FirmwareFile f) => FlashTarget(f, f.address)).toList();
    String? err;
    int bytes = 0;
    try {
      await model.flasher.flashBin(
        targets,
        cfg,
        (FlashProgress p) {
          bytes = p.done;
          model.setProgress(p);
        },
        cancelled: () => model.cancelRequested,
      );
    } catch (e) {
      err = '$e';
    }
    model.addHistory(files.map((FirmwareFile f) => f.name).join(', '), err == null, bytes);
    model
      ..setBusy(false)
      ..setProgress(null);
    _toast(err ?? s.t('done'));
  }

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final st = AppScope.of(context).settings;
    final model = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: <Widget>[
        // 设备卡
        SectionCard(
          title: s.t('device'),
          trailing: IconButton(icon: const Icon(Icons.sync_rounded), onPressed: () => model.rescan()),
          children: <Widget>[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.memory_rounded),
              title: Text(model.connected
                  ? (model.selected?.driverName.isEmpty ?? true ? model.selected!.deviceName : model.selected!.driverName)
                  : s.t('device_none')),
              subtitle: Text(model.mac != null ? 'MAC ${model.mac}' : (model.detectedChip?.label ?? s.t('chip_auto'))),
              trailing: TextButton(onPressed: () => showDeviceSheet(context), child: Text(s.t('connect'))),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // 固件文件卡
        SectionCard(
          title: s.t('firmware'),
          trailing: IconButton(icon: const Icon(Icons.playlist_add_rounded), onPressed: _addFiles),
          children: <Widget>[
            if (files.isEmpty) EmptyState(icon: Icons.description_rounded, text: s.t('add_file')),
            for (int i = 0; i < files.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_rounded),
                title: Text(files[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${files[i].sizeText} · 0x${files[i].address.toRadixString(16).toUpperCase()}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded),
                  onPressed: () => setState(() => files.removeAt(i)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // 传输配置卡：需求 4 删除高级模式门控后，SPI / 容量 / 擦除 / 重启常驻显示
        SectionCard(
          title: s.t('transport'),
          children: <Widget>[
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
              label: s.t('compress'),
              hint: st.compressEnabled ? s.t('compress_hint') : s.t('compress_disabled'),
              control: Switch(
                value: st.compressEnabled ? st.compress : false,
                onChanged: st.compressEnabled ? (bool v) => st.setCompress(v) : null,
              ),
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
            const Divider(height: 20),
            LabeledRow(
              label: s.t('spi_freq'),
              control: OptionDropdown<String>(
                values: const <String>['20m', '26m', '40m', '80m'],
                value: st.flashFreq,
                label: (String v) => v,
                onChanged: st.setFlashFreq,
              ),
            ),
            LabeledRow(
              label: s.t('spi_mode'),
              control: OptionDropdown<String>(
                values: const <String>['qio', 'qout', 'dio', 'dout'],
                value: st.flashMode,
                label: (String v) => v,
                onChanged: st.setFlashMode,
              ),
            ),
            LabeledRow(
              label: s.t('flash_size'),
              control: OptionDropdown<String>(
                values: const <String>['detect', '256k', '512k', '1m', '2m', '4m', '8m', '16m', '32m'],
                value: st.flashSize,
                label: (String v) => v,
                onChanged: st.setFlashSize,
              ),
            ),
            LabeledRow(label: s.t('erase_all'), control: Switch(value: st.eraseFirst, onChanged: st.setErase)),
            LabeledRow(label: s.t('reset_after'), control: Switch(value: st.resetAfter, onChanged: st.setReset)),
          ],
        ),
        const SizedBox(height: 12),
        if (model.progress != null)
          SectionCard(
            title: s.t('progress'),
            children: <Widget>[
              LinearProgressIndicator(
                value: model.progress!.fraction,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                '${model.progress!.done} / ${model.progress!.total} B · '
                '${(model.progress!.bytesPerSecond / 1024).toStringAsFixed(0)} KB/s',
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
              ),
            ],
          ),
        if (model.progress != null) const SizedBox(height: 12),
        TipCard(text: s.t('tip_flash')),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: model.busy ? null : _start,
          icon: const Icon(Icons.rocket_launch_rounded),
          label: Text(model.busy ? s.t('stage_write') : s.t('start_flash')),
        ),
        if (model.busy) ...<Widget>[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => model.requestCancel(),
            icon: const Icon(Icons.stop_circle_outlined),
            label: Text(s.t('cancel')),
          ),
        ],
      ],
    );
  }
}
