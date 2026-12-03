/// esptool 的 SLIP 编解码（ESP_SLIP_READ / ESP_SLIP_WRITE 宏的等价实现）。
library;

class Slip {
  static const int END = 0xC0;
  static const int ESC = 0xDB;
  static const int ESC_END = 0xDC;
  static const int ESC_ESC = 0xDD;

  /// 把一帧原始数据编码成 SLIP 字节串。
  static List<int> encode(List<int> raw) {
    final out = <int>[];
    for (final b in raw) {
      switch (b) {
        case END:
          out..add(ESC)..add(ESC_END);
        case ESC:
          out..add(ESC)..add(ESC_ESC);
        default:
          out.add(b);
      }
    }
    out.add(END);
    return out;
  }

  /// 增量解码器：喂入收到的字节，返回已完整的帧。
  final List<int> _buf = <int>[];
  bool _escaped = false;

  List<List<int>> feed(List<int> bytes) {
    final frames = <List<int>>[];
    for (final b in bytes) {
      if (_escaped) {
        _escaped = false;
        if (b == ESC_END) {
          _buf.add(END);
        } else if (b == ESC_ESC) {
          _buf.add(ESC);
        } else {
          // 协议错误：丢弃当前缓冲，重新同步
          _buf.clear();
          continue;
        }
      } else if (b == ESC) {
        _escaped = true;
      } else if (b == END) {
        if (_buf.isNotEmpty) {
          frames.add(List<int>.from(_buf));
          _buf.clear();
        }
      } else {
        _buf.add(b);
      }
    }
    return frames;
  }

  void reset() {
    _buf.clear();
    _escaped = false;
  }
}
