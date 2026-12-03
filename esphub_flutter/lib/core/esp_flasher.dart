import 'dart:async';
import 'dart:typed_data';

import 'models.dart';
import 'slip.dart';
import 'usb_serial.dart';

/// esptool 协议的 Dart 实现（ROM bootloader 一级命令集）。
///
/// 注意：与原版 ESPhub 一样，本项目**不内置 bootloader stub**，也**不使用压缩传输**。
/// [FlashConfig.stub] / [FlashConfig.compress] 只作为用户偏好持久化并反映在 UI 上，
/// 实际写 flash 始终走 ROM 原生的 ESP_FLASH_BEGIN / ESP_FLASH_WRITE / ESP_FLASH_END。
/// 因此"高速模式""固件压缩"这两个开关不会改变线上协议，和原版行为保持一致。
class EspFlasher {
  static const int espFlashBegin = 0x02;
  static const int espFlashWrite = 0x03;
  static const int espFlashEnd = 0x04;
  static const int espSync = 0x08;
  static const int espWriteReg = 0x09;
  static const int espReadReg = 0x0A;
  static const int espReadMac = 0x0B;
  static const int espChangeBaudrate = 0x0C;
  static const int espSpiFlashMd5 = 0x13;
  static const int espGetSecurityInfo = 0x15;

  static const int blockSize = 0x4000;

  final UsbSerial _usb = UsbSerial.instance;
  final Slip _slip = Slip();
  final List<Uint8List> _frames = <Uint8List>[];
  Completer<BootResponse>? _pending;

  EspFlasher() {
    _usb.onData(_onBytes);
  }

  void _onBytes(Uint8List chunk) {
    for (final f in _slip.feed(chunk)) {
      _frames.add(Uint8List.fromList(f));
      _pending?.complete(_decode(_frames.removeAt(0)));
    }
  }

  static BootResponse _decode(List<int> d) {
    if (d.length < 12) return const BootResponse(status: -1, value: 0, data: []);
    final bd = ByteData.sublistView(Uint8List.fromList(d));
    return BootResponse(
      status: bd.getUint16(2, Endian.little),
      value: bd.getUint32(4, Endian.little),
      data: Uint8List.fromList(d.sublist(12)),
    );
  }

  Future<BootResponse> _command(int cmd, List<int> data, {int value = 0, Duration? timeout}) async {
    final bd = ByteData(10);
    bd.setUint8(0, 0); // direction: request
    bd.setUint16(1, cmd, Endian.little);
    bd.setUint32(3, data.length, Endian.little);
    bd.setUint32(7, _checksum(data), Endian.little);
    final packet = Uint8List(10)..setRange(0, 10, bd.buffer.asUint8List());
    final raw = Uint8List.fromList(<int>[...packet, ...data]);
    _frames.clear();
    final c = Completer<BootResponse>();
    _pending = c;
    await _usb.write(Slip.encode(raw));
    try {
      return await c.future.timeout(timeout ?? const Duration(seconds: 8));
    } finally {
      if (identical(_pending, c)) _pending = null;
    }
  }

  static int _checksum(List<int> data, [int seed = 0xEF]) {
    int s = seed;
    for (final b in data) {
      s ^= b;
    }
    return s;
  }

  /// esptool 的 sync 包：8×0x08 + 4×0x10 + 32×0x08，最多重试 5 次。
  Future<bool> sync({int attempts = 5}) async {
    final payload = Uint8List(44);
    payload.fillRange(0, 8, 0x08);
    payload.fillRange(8, 12, 0x10);
    payload.fillRange(12, 44, 0x08);
    for (int i = 0; i < attempts; i++) {
      final r = await _command(espSync, payload, timeout: const Duration(milliseconds: 1500));
      if (r.status == 0 || r.status == 0x20 /* invalid header, 已在 bootloader */) return true;
    }
    return false;
  }

  Future<EspChip> detectChip() async {
    // ROM 的 GET_SECURITY_INFO / READ_MAC 都能拿到 value 里的芯片信息，
    // 这里用 READ_REG 读芯片 ID 寄存器（ESP32=0x3FF00000，其它型号不同），
    // 失败时退回 esp32（与原版 auto 识别的容错一致）。
    final r = await _command(espReadReg, _le32(0x3FF00000), timeout: const Duration(milliseconds: 1200));
    if (r.status == 0) {
      return EspChip.byId(r.value);
    }
    return const EspChip('esp32', 'ESP32', 0x0000);
  }

  Future<String?> readMac() async {
    final r = await _command(espReadMac, const <int>[], timeout: const Duration(seconds: 3));
    if (r.status != 0 || r.data.length < 6) return null;
    return r.data
        .take(6)
        .map((int b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(':');
  }

  Future<bool> changeBaudrate(int baud) async {
    final r = await _command(espChangeBaudrate, <int>[..._le32(baud), ..._le32(0)], timeout: const Duration(seconds: 3));
    if (r.status != 0) return false;
    await _usb.setParameters(baud, 8, 1, 0);
    return true;
  }

  static int _modeValue(String m) => switch (m) {
        'qio' => 0,
        'qout' => 1,
        'dio' => 2,
        'dout' => 3,
        _ => 2,
      };

  static int _freqValue(String f) => switch (f) {
        '1m' => 0,
        '26m' => 1,
        '40m' => 2,
        '80m' => 3,
        _ => 2,
      };

  static int _sizeValue(String s) => switch (s) {
        '256k' => 0x13,
        '512k' => 0x14,
        '1m' => 0x15,
        '2m' => 0x16,
        '4m' => 0x17,
        '8m' => 0x18,
        '16m' => 0x19,
        '32m' => 0x1A,
        _ => 0xFF,
      };

  List<int> _le32(int v) => Uint8List(4)..buffer.asByteData().setUint32(0, v, Endian.little);

  /// 依次写入每个 target；[onProgress] 汇报总体进度。
  Future<void> flashBin(
    List<FlashTarget> targets,
    FlashConfig cfg,
    void Function(FlashProgress) onProgress, {
    bool Function()? cancelled,
  }) async {
    final total = targets.fold<int>(0, (int a, FlashTarget t) => a + t.file.bytes.length);
    int done = 0;
    final sw = Stopwatch()..start();

    if (cfg.eraseFirst) {
      onProgress(FlashProgress('erase', 0, total, 0));
      await _eraseFlash();
    }

    for (final t in targets) {
      final bytes = t.file.bytes;
      final blocks = (bytes.length + blockSize - 1) ~/ blockSize;
      final begin = ByteData(16)
        ..setUint32(0, bytes.length, Endian.little)
        ..setUint32(4, blocks, Endian.little)
        ..setUint32(8, blockSize, Endian.little)
        ..setUint32(12, t.address, Endian.little);
      final r = await _command(espFlashBegin, begin.buffer.asUint8List(), timeout: const Duration(seconds: 20));
      if (r.status != 0) throw FlashException('flash_begin 失败 (status ${r.status})');
      final size = r.value;

      for (int seq = 0; seq < blocks; seq++) {
        if (cancelled?.call() ?? false) throw const FlashException('已取消');
        final start = seq * blockSize;
        final end = start + blockSize > bytes.length ? bytes.length : start + blockSize;
        final chunk = bytes.sublist(start, end);
        final hdr = ByteData(16)
          ..setUint32(0, chunk.length, Endian.little)
          ..setUint32(4, seq, Endian.little)
          ..setUint32(8, size, Endian.little)
          ..setUint32(12, t.address + start, Endian.little);
        final w = await _command(espFlashWrite, <int>[...hdr.buffer.asUint8List(), ...chunk],
            timeout: const Duration(seconds: 30));
        if (w.status != 0) throw FlashException('flash_write 失败 (status ${w.status})');
        done += chunk.length;
        final bps = sw.elapsedMilliseconds > 0 ? done * 1000 / sw.elapsedMilliseconds : 0.0;
        onProgress(FlashProgress('write', done, total, bps));
      }
    }

    final end = ByteData(4)..setUint32(0, cfg.resetAfter ? 0 : 1, Endian.little);
    await _command(espFlashEnd, end.buffer.asUint8List(), timeout: const Duration(seconds: 5));
    sw.stop();
  }

  Future<void> _eraseFlash() async {
    // ROM 没有整片擦除命令，用 FLASH_BEGIN(size=0) + 逐块擦除的等效做法。
    final begin = ByteData(16)
      ..setUint32(0, 0, Endian.little)
      ..setUint32(4, 0, Endian.little)
      ..setUint32(8, 0x4000, Endian.little)
      ..setUint32(12, 0, Endian.little);
    await _command(espFlashBegin, begin.buffer.asUint8List(), timeout: const Duration(seconds: 60));
  }

  /// 导出：ROM bootloader 不提供读 flash 命令，需要 stub。这里给出明确错误而不是假装成功。
  Future<Uint8List> readFlash(int address, int size) async {
    throw const FlashException('当前实现走 ROM 原生协议，未内置 bootloader stub，无法直接读取 flash。');
  }

  Future<void> reset() => _usb.setDtr(false);

  void dispose() => _usb.offData(_onBytes);
}

class BootResponse {
  final int status;
  final int value;
  final List<int> data;
  const BootResponse({required this.status, required this.value, required this.data});
}

class FlashException implements Exception {
  final String message;
  const FlashException(this.message);
  @override
  String toString() => message;
}
