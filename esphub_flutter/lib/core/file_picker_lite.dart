import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

class PickedFile {
  final String name;
  final Uint8List bytes;
  const PickedFile(this.name, this.bytes);
}

/// 自研平台通道：文件选择 + 系统分享。
/// 不引 file_picker / share_plus —— file_picker 的 Android 端经 jni/FFI，
/// 会连带要求下载整个 Android NDK（约 2GB），代价太大。
class PlatformFiles {
  PlatformFiles._();
  static final PlatformFiles instance = PlatformFiles._();
  static const MethodChannel _ch = MethodChannel('io.esphub.app/files');

  Future<List<PickedFile>> pickFiles({String mime = '*/*'}) async {
    if (!Platform.isAndroid) throw UnsupportedError('当前平台未实现文件选择');
    final raw = await _ch.invokeMethod<List<Object?>>('pickFiles', <String, Object?>{'mime': mime});
    return (raw ?? const <Object?>[])
        .whereType<Map<Object?, Object?>>()
        .map((Map<Object?, Object?> m) => PickedFile(
              m['name'] as String? ?? 'firmware.bin',
              (m['bytes'] as Uint8List?) ?? Uint8List(0),
            ))
        .toList();
  }

  Future<void> shareFile(String path, String name) async {
    if (!Platform.isAndroid) throw UnsupportedError('当前平台未实现系统分享');
    await _ch.invokeMethod<void>('shareFile', <String, Object?>{'path': path, 'name': name});
  }
}
