import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'models.dart';

/// 与 android/app/.../UsbSerialPlugin.kt 对应的平台通道封装。
/// 桌面端（保留的 Windows/Linux 构建）没有实现，调用会抛 MissingPluginException，
/// 上层按"当前平台不支持 USB 烧录"处理。
class UsbSerial {
  UsbSerial._();
  static final UsbSerial instance = UsbSerial._();

  static const MethodChannel _ch = MethodChannel('io.esphub.app/usb');
  static const EventChannel _rx = EventChannel('io.esphub.app/usb_rx');

  final List<void Function(Uint8List)> _listeners = <void Function(Uint8List)>[];
  bool _streamBound = false;

  void _bind() {
    if (_streamBound) return;
    _streamBound = true;
    _rx.receiveBroadcastStream().listen((Object? e) {
      if (e is Uint8List) {
        for (final l in List<void Function(Uint8List)>.from(_listeners)) {
          l(e);
        }
      }
    }, onError: (Object _) {});
  }

  void onData(void Function(Uint8List) cb) {
    _bind();
    _listeners.add(cb);
  }

  void offData(void Function(Uint8List) cb) => _listeners.remove(cb);

  Future<List<UsbDeviceInfo>> listDevices() async {
    final raw = await _ch.invokeListMethod<Object?>('listDevices');
    return (raw ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map((Map<Object?, Object?> m) => UsbDeviceInfo.fromMap(m))
        .toList();
  }

  Future<bool> hasPermission(String deviceName) =>
      _ch.invokeMethod<bool>('hasPermission', <String, Object?>{'deviceName': deviceName}).then((bool? v) => v ?? false);

  Future<bool> requestPermission(String deviceName) => _ch
      .invokeMethod<bool>('requestPermission', <String, Object?>{'deviceName': deviceName})
      .then((bool? v) => v ?? false);

  Future<void> open(String deviceName) => _ch.invokeMethod<void>('open', <String, Object?>{'deviceName': deviceName});

  Future<void> setParameters(int baud, int dataBits, int stopBits, int parity) =>
      _ch.invokeMethod<void>('setParameters', <String, Object?>{
        'baud': baud,
        'dataBits': dataBits,
        'stopBits': stopBits,
        'parity': parity,
      });

  Future<void> setDtr(bool on) => _ch.invokeMethod<void>('setModem', <String, Object?>{'dtr': on, 'rts': null});

  Future<void> setRts(bool on) => _ch.invokeMethod<void>('setModem', <String, Object?>{'dtr': null, 'rts': on});

  /// 经典的 auto-reset 时序：DTR/RTS 组合进入下载模式。
  Future<void> enterBootMode() async {
    await setDtr(false);
    await setRts(true);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await setDtr(true);
    await setRts(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await setDtr(false);
  }

  Future<void> write(List<int> bytes) =>
      _ch.invokeMethod<void>('write', <String, Object?>{'bytes': Uint8List.fromList(bytes)});

  Future<void> close() => _ch.invokeMethod<void>('close');

  Future<bool> isOpen() => _ch.invokeMethod<bool>('isOpen').then((bool? v) => v ?? false);
}
