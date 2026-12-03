import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum SeedSource { preset, picker, wallpaper }

/// 常用色预设（Material 色卡里辨识度高的 10 个）。
const List<int> kPresetSeeds = <int>[
  0xFF22C55E, // 绿（原版主色）
  0xFF10B981, // 薄荷
  0xFF0EA5E9, // 天蓝
  0xFF3B82F6, // 蓝
  0xFF6366F1, // 靛
  0xFFA855F7, // 紫
  0xFFEC4899, // 粉
  0xFFF59E0B, // 琥珀
  0xFFEF4444, // 红
  0xFF64748B, // 石板灰
];

class HistoryEntry {
  final String title;
  final int at;
  final bool ok;
  final int bytes;
  const HistoryEntry(this.title, this.at, this.ok, this.bytes);

  Map<String, Object?> toMap() => <String, Object?>{'t': title, 'a': at, 'o': ok, 'b': bytes};

  static HistoryEntry fromMap(Map<Object?, Object?> m) => HistoryEntry(
        m['t'] as String? ?? '',
        (m['a'] as num?)?.toInt() ?? 0,
        m['o'] as bool? ?? false,
        (m['b'] as num?)?.toInt() ?? 0,
      );
}

/// 全局偏好。所有值落 SharedPreferences，和原版一致。
///
/// 相比原版删掉了「高级模式」开关：原先被它门控的 SPI 频率 / SPI 模式 / Flash 容量 /
/// 擦除 / 重启策略现在常驻显示，功能没有缩水，只是不再有隐藏层。
class AppSettings extends ChangeNotifier {
  static const String _kSeed = 'seed_argb';
  static const String _kSeedSource = 'seed_source';
  static const String _kThemeMode = 'theme_mode';
  static const String _kBaud = 'baud';
  static const String _kStub = 'stub_mode';
  static const String _kCompress = 'compress';
  static const String _kChip = 'chip';
  static const String _kFlashFreq = 'flash_freq';
  static const String _kFlashMode = 'flash_mode';
  static const String _kFlashSize = 'flash_size';
  static const String _kErase = 'erase_first';
  static const String _kReset = 'reset_after';
  static const String _kDumpAddr = 'dump_addr';
  static const String _kDumpSize = 'dump_size';
  static const String _kHistory = 'history';
  static const String _kLanguage = 'language';

  SharedPreferences? _sp;

  int seedArgb = 0xFF22C55E;
  SeedSource seedSource = SeedSource.preset;
  String themeMode = 'system';
  int baudRate = 460800;
  bool stubMode = true;
  bool compress = true;
  String chip = 'auto';
  String flashFreq = '40m';
  String flashMode = 'dio';
  String flashSize = 'detect';
  bool eraseFirst = false;
  bool resetAfter = true;
  String dumpAddress = '0x00000000';
  String dumpSize = '4MB';
  String language = 'zh';
  final List<HistoryEntry> history = <HistoryEntry>[];

  /// 高速模式关掉时被"顺带关掉"的压缩值，重新打开高速模式要还原它。
  bool _compressBeforeStubOff = true;

  /// 高速模式关闭时固件压缩必须禁用。
  bool get compressEnabled => stubMode;

  Future<void> load() async {
    final sp = await SharedPreferences.getInstance();
    _sp = sp;
    seedArgb = sp.getInt(_kSeed) ?? seedArgb;
    seedSource = SeedSource.values[sp.getInt(_kSeedSource) ?? 0];
    themeMode = sp.getString(_kThemeMode) ?? themeMode;
    baudRate = sp.getInt(_kBaud) ?? baudRate;
    stubMode = sp.getBool(_kStub) ?? stubMode;
    compress = sp.getBool(_kCompress) ?? compress;
    _compressBeforeStubOff = compress;
    chip = sp.getString(_kChip) ?? chip;
    flashFreq = sp.getString(_kFlashFreq) ?? flashFreq;
    flashMode = sp.getString(_kFlashMode) ?? flashMode;
    flashSize = sp.getString(_kFlashSize) ?? flashSize;
    eraseFirst = sp.getBool(_kErase) ?? eraseFirst;
    resetAfter = sp.getBool(_kReset) ?? resetAfter;
    dumpAddress = sp.getString(_kDumpAddr) ?? dumpAddress;
    dumpSize = sp.getString(_kDumpSize) ?? dumpSize;
    language = sp.getString(_kLanguage) ?? language;
    for (final m in sp.getStringList(_kHistory) ?? const <String>[]) {
      final parts = m.split('|');
      if (parts.length == 4) {
        history.add(HistoryEntry(parts[0], int.tryParse(parts[1]) ?? 0, parts[2] == '1', int.tryParse(parts[3]) ?? 0));
      }
    }
    notifyListeners();
  }

  void _save(String key, Object? v) {
    final sp = _sp;
    if (sp == null) return;
    if (v is String) {
      sp.setString(key, v);
    } else if (v is int) {
      sp.setInt(key, v);
    } else if (v is bool) {
      sp.setBool(key, v);
    }
  }

  void setSeed(int argb) {
    seedArgb = argb;
    seedSource = SeedSource.picker;
    _save(_kSeed, argb);
    _save(_kSeedSource, seedSource.index);
    notifyListeners();
  }

  void setPresetSeed(int argb) {
    seedArgb = argb;
    seedSource = SeedSource.preset;
    _save(_kSeed, argb);
    _save(_kSeedSource, seedSource.index);
    notifyListeners();
  }

  void setSeedSource(SeedSource s) {
    seedSource = s;
    _save(_kSeedSource, s.index);
    notifyListeners();
  }

  void setThemeMode(String m) {
    themeMode = m;
    _save(_kThemeMode, m);
    notifyListeners();
  }

  void setLanguage(String l) {
    language = l;
    _save(_kLanguage, l);
    notifyListeners();
  }

  void setBaud(int b) {
    baudRate = b;
    _save(_kBaud, b);
    notifyListeners();
  }

  /// 需求 6：高速模式关闭 -> 固件压缩同步置为关闭且禁用；重新打开 -> 恢复原状态。
  void setStubMode(bool on) {
    if (stubMode == on) return;
    stubMode = on;
    if (!on) {
      if (compress) {
        _compressBeforeStubOff = true;
        compress = false;
        _save(_kCompress, false);
      }
    } else {
      compress = _compressBeforeStubOff;
      _save(_kCompress, compress);
    }
    _save(_kStub, on);
    notifyListeners();
  }

  void setCompress(bool on) {
    if (!compressEnabled) return; // 禁用状态下不接受修改
    compress = on;
    _compressBeforeStubOff = on;
    _save(_kCompress, on);
    notifyListeners();
  }

  void setChip(String c) {
    chip = c;
    _save(_kChip, c);
    notifyListeners();
  }

  void setFlashFreq(String v) {
    flashFreq = v;
    _save(_kFlashFreq, v);
    notifyListeners();
  }

  void setFlashMode(String v) {
    flashMode = v;
    _save(_kFlashMode, v);
    notifyListeners();
  }

  void setFlashSize(String v) {
    flashSize = v;
    _save(_kFlashSize, v);
    notifyListeners();
  }

  void setErase(bool v) {
    eraseFirst = v;
    _save(_kErase, v);
    notifyListeners();
  }

  void setReset(bool v) {
    resetAfter = v;
    _save(_kReset, v);
    notifyListeners();
  }

  void setDumpAddress(String v) {
    dumpAddress = v;
    _save(_kDumpAddr, v);
    notifyListeners();
  }

  void setDumpSize(String v) {
    dumpSize = v;
    _save(_kDumpSize, v);
    notifyListeners();
  }

  void addHistory(String title, bool ok, int bytes) {
    history.insert(0, HistoryEntry(title, DateTime.now().millisecondsSinceEpoch, ok, bytes));
    if (history.length > 50) history.removeRange(50, history.length);
    _sp?.setStringList(
      _kHistory,
      history.map((HistoryEntry e) => '${e.title}|${e.at}|${e.ok ? 1 : 0}|${e.bytes}').toList(),
    );
    notifyListeners();
  }

  void clearHistory() {
    history.clear();
    _sp?.setStringList(_kHistory, const <String>[]);
    notifyListeners();
  }

  Color get seedColor => Color(seedArgb);
}
