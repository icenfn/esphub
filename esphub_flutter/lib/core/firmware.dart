import 'dart:typed_data';

import 'models.dart';

/// 解析 .bin：识别 bin 头（magic 0xE9）、读 segments、必要时重写 entry/flash 字段。
/// 另外负责把多份固件合并成整块镜像（导出/烧录前的地址对齐）。
class FirmwareParser {
  static const int magic = 0xE9;

  /// 依据文件名与头部结构猜测类型，和原版一致：带 0x1000/0x0 偏移的整块算 merged。
  static FirmwareKind detectKind(List<int> bytes) {
    if (bytes.length < 8) return FirmwareKind.unknown;
    if (bytes[0] != magic) return FirmwareKind.unknown;
    final segments = bytes[1];
    // 单 segment 且入口在 app 区 -> app；多 segment 通常是合并固件的某一段
    if (segments == 1) return FirmwareKind.app;
    return FirmwareKind.merged;
  }

  /// 各类型默认烧录地址（ESP32 家族）。
  static int defaultAddress(FirmwareKind kind) => switch (kind) {
        FirmwareKind.merged => 0x00000000,
        FirmwareKind.app => 0x00010000,
        FirmwareKind.unknown => 0x00000000,
      };

  /// 读取 bin 头信息，用于 UI 展示与校验。
  static EspImageHeader? readHeader(List<int> bytes) {
    if (bytes.length < 8 || bytes[0] != magic) return null;
    final b = Uint8List.fromList(bytes);
    return EspImageHeader(
      flashMode: b[2],
      flashFreq: b[3],
      flashSizeRaw: b[4],
      entry: b.buffer.asByteData(b.offsetInBytes + 24, 4).getUint32(0, Endian.little),
      segmentCount: b[1],
    );
  }

  /// 校验镜像是否自洽：magic、segment 长度不越界。
  static String? validate(List<int> bytes) {
    if (bytes.isEmpty) return 'empty';
    if (bytes[0] != magic) return 'bad_magic';
    final b = Uint8List.fromList(bytes);
    final segments = b[1];
    int off = 8;
    for (int i = 0; i < segments; i++) {
      if (off + 8 > b.length) return 'truncated';
      final len = b.buffer.asByteData(b.offsetInBytes + off, 4).getUint32(0, Endian.little);
      off += 8 + len;
      if (off > b.length) return 'truncated';
    }
    return null;
  }

  /// 把若干 (address, bytes) 合成一块从 min(address) 开始的连续镜像，空洞填 0xFF。
  static Uint8List merge(List<FlashTarget> targets) {
    if (targets.isEmpty) return Uint8List(0);
    int lo = targets.map((FlashTarget t) => t.address).reduce((int a, int b) => a < b ? a : b);
    int hi = 0;
    for (final t in targets) {
      final end = t.address + t.file.bytes.length;
      if (end > hi) hi = end;
    }
    final out = Uint8List(hi - lo)..fillRange(0, hi - lo, 0xFF);
    for (final t in targets) {
      out.setRange(t.address - lo, t.address - lo + t.file.bytes.length, t.file.bytes);
    }
    return out;
  }
}

class EspImageHeader {
  final int flashMode;
  final int flashFreq;
  final int flashSizeRaw;
  final int entry;
  final int segmentCount;
  const EspImageHeader({
    required this.flashMode,
    required this.flashFreq,
    required this.flashSizeRaw,
    required this.entry,
    required this.segmentCount,
  });

  static String modeName(int v) => switch (v) {
        0 => 'qio',
        1 => 'qout',
        2 => 'dio',
        3 => 'dout',
        _ => '0x${v.toRadixString(16)}',
      };

  static String freqName(int v) => switch (v) {
        0 => '1m',
        1 => '26m',
        2 => '40m',
        3 => '80m',
        _ => '0x${v.toRadixString(16)}',
      };
}
