import 'package:flutter/material.dart';

import '../core/models.dart';
import '../l10n.dart';
import 'state.dart';

/// 设备选择面板。图标换成 cable / memory，不再用原版的 USB 三叉与链条。
Future<void> showDeviceSheet(BuildContext context) async {
  final s = stringsOf(context);
  final model = AppScope.of(context);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (BuildContext ctx) {
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Text(s.t('device'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            if (model.devices.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(s.t('device_none'), textAlign: TextAlign.center),
              ),
            for (final d in model.devices)
              ListTile(
                leading: const Icon(Icons.cable_rounded),
                title: Text(d.driverName.isEmpty ? d.deviceName : d.driverName),
                subtitle: Text(d.vidPid),
                trailing: d.hasPermission
                    ? const Icon(Icons.play_circle_fill_rounded)
                    : TextButton(
                        onPressed: () => model.requestPermission(d),
                        child: Text(s.t('grant')),
                      ),
                onTap: d.hasPermission
                    ? () async {
                        Navigator.pop(ctx);
                        await model.connect(d);
                      }
                    : null,
              ),
            if (model.connected)
              ListTile(
                leading: const Icon(Icons.power_settings_new),
                title: Text(s.t('disconnect')),
                onTap: () async {
                  Navigator.pop(ctx);
                  await model.disconnect();
                },
              ),
          ],
        ),
      );
    },
  );
}
