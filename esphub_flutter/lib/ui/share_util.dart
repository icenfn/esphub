import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../core/file_picker_lite.dart';

/// 写到应用私有目录再交给系统分享面板，不申请任何存储权限。
Future<void> writeAndShare(String name, Uint8List bytes) async {
  final dir = await getApplicationSupportDirectory();
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes, flush: true);
  await PlatformFiles.instance.shareFile(f.path, name);
}
