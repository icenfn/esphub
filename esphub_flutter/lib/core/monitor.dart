import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'usb_serial.dart';

/// 串口监视器：把收到的字节按行切出来，保留 ANSI 转义（原版也做了同样的粗过滤）。
class MonitorSession {
  final int maxLines = 800;
  final List<String> lines = <String>[];
  final StreamController<String> _ctl = StreamController<String>.broadcast();

  final BytesBuilder _line = BytesBuilder();
  bool _running = false;
  int _bytes = 0;

  Stream<String> get onLine => _ctl.stream;
  bool get isRunning => _running;
  int get receivedBytes => _bytes;

  void _onData(Uint8List chunk) {
    _bytes += chunk.length;
    for (final b in chunk) {
      if (b == 0x0A) {
        _flush();
      } else if (b == 0x0D) {
        _flush();
      } else if (b == 0x08) {
        if (_line.length > 0) _flush();
      } else {
        _line.addByte(b);
        if (_line.length > 4096) _flush();
      }
    }
  }

  void _flush() {
    if (_line.length == 0) return;
    final raw = utf8.decode(_line.toBytes(), allowMalformed: true);
    _line.clear();
    final text = _stripAnsi(raw).trimRight();
    lines.add(text);
    if (lines.length > maxLines) lines.removeRange(0, lines.length - maxLines);
    if (!_ctl.isClosed) _ctl.add(text);
  }

  static final RegExp _ansi = RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]');
  static String _stripAnsi(String s) => s.replaceAll(_ansi, '');

  Future<void> start(int baud) async {
    final usb = UsbSerial.instance;
    _running = true;
    lines.clear();
    _bytes = 0;
    usb.onData(_onData);
    await usb.setParameters(baud, 8, 1, 0);
  }

  Future<void> send(String text) => UsbSerial.instance.write(utf8.encode(text));

  Future<void> stop() async {
    _running = false;
    UsbSerial.instance.offData(_onData);
  }

  void clear() {
    lines.clear();
    _bytes = 0;
  }

  void dispose() {
    stop();
    _ctl.close();
  }
}
