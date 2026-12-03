import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/esp_flasher.dart';
import '../data/settings.dart';
import '../core/models.dart';
import '../core/usb_serial.dart';
import '../data/settings.dart';

/// 跨页面共享的运行态：设备列表、连接状态、烧录进度。
class AppModel extends ChangeNotifier {
  final AppSettings settings;

  AppModel(this.settings);

  List<UsbDeviceInfo> devices = <UsbDeviceInfo>[];
  UsbDeviceInfo? selected;
  bool connecting = false;
  bool connected = false;
  String? mac;
  EspChip? detectedChip;
  bool busy = false;
  bool cancelRequested = false;
  FlashProgress? progress;
  String? lastError;

  final EspFlasher _flasher = EspFlasher();

  Future<void> rescan() async {
    try {
      final list = await UsbSerial.instance.listDevices();
      devices = list;
      if (selected != null && !list.any((UsbDeviceInfo d) => d.deviceName == selected!.deviceName)) {
        selected = null;
        connected = false;
        mac = null;
      }
    } catch (_) {
      devices = <UsbDeviceInfo>[];
    }
    notifyListeners();
  }

  Future<bool> requestPermission(UsbDeviceInfo d) async {
    try {
      final ok = await UsbSerial.instance.requestPermission(d.deviceName);
      await rescan();
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<bool> connect(UsbDeviceInfo d) async {
    connecting = true;
    lastError = null;
    notifyListeners();
    try {
      if (!d.hasPermission) {
        final granted = await UsbSerial.instance.requestPermission(d.deviceName);
        if (!granted) {
          lastError = 'permission_denied';
          return false;
        }
      }
      await UsbSerial.instance.open(d.deviceName);
      await UsbSerial.instance.setParameters(115200, 8, 1, 0);
      await UsbSerial.instance.enterBootMode();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final ok = await _flasher.sync();
      if (!ok) {
        lastError = 'sync_failed';
        return false;
      }
      mac = await _flasher.readMac();
      if (settings.chip == 'auto') detectedChip = await _flasher.detectChip();
      connected = true;
      selected = d;
      return true;
    } catch (e) {
      lastError = '$e';
      return false;
    } finally {
      connecting = false;
      notifyListeners();
    }
  }

  Future<void> disconnect() async {
    try {
      await UsbSerial.instance.close();
    } catch (_) {}
    connected = false;
    mac = null;
    notifyListeners();
  }

  EspFlasher get flasher => _flasher;

  List<HistoryEntry> get history => settings.history;

  void addHistory(String title, bool ok, int bytes) {
    settings.addHistory(title, ok, bytes);
    notifyListeners();
  }

  void clearHistory() {
    settings.clearHistory();
    notifyListeners();
  }

  void setProgress(FlashProgress? p) {
    progress = p;
    notifyListeners();
  }

  void setBusy(bool b) {
    busy = b;
    notifyListeners();
  }

  void requestCancel() {
    cancelRequested = true;
    notifyListeners();
  }

  void resetCancel() {
    cancelRequested = false;
  }

  @override
  void dispose() {
    _flasher.dispose();
    super.dispose();
  }
}

/// InheritedWidget 形式的依赖注入，避免引入状态管理库。
class AppScope extends InheritedWidget {
  final AppModel model;
  const AppScope({super.key, required this.model, required super.child});

  static AppModel of(BuildContext context) {
    final w = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(w != null, 'AppScope not found in context');
    return w!.model;
  }

  @override
  bool updateShouldNotify(covariant AppScope oldWidget) => model != oldWidget.model;
}
