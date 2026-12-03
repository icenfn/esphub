/// 领域模型：设备、固件文件、烧录配置与进度。
library;

/// 原版 ESPFlash / esptool 支持的芯片。value 是 esptool 的 --chip 名称，
/// id 是芯片 ID（ESP32-S3=0x0009 等），ESP8266 用 0xFFFF 特判。
class EspChip {
  final String value;
  final String label;
  final int? id;
  const EspChip(this.value, this.label, this.id);

  static const List<EspChip> all = <EspChip>[
    EspChip('auto', '自动识别', null),
    EspChip('esp32', 'ESP32', 0x0000),
    EspChip('esp32-s2', 'ESP32-S2', 0x0002),
    EspChip('esp32-s3', 'ESP32-S3', 0x0009),
    EspChip('esp32-c2', 'ESP32-C2', 0x000C),
    EspChip('esp32-c3', 'ESP32-C3', 0x0005),
    EspChip('esp32-c5', 'ESP32-C5', 0x0017),
    EspChip('esp32-c6', 'ESP32-C6', 0x000D),
    EspChip('esp32-h2', 'ESP32-H2', 0x0010),
    EspChip('esp32-h4', 'ESP32-H4', 0x001A),
    EspChip('esp32-p4', 'ESP32-P4', 0x0012),
    EspChip('esp8266', 'ESP8266', 0xFFFF),
  ];

  static EspChip byValue(String v) => all.firstWhere((EspChip c) => c.value == v, orElse: () => all.first);

  static EspChip byId(int id) => all.firstWhere(
        (EspChip c) => c.id == id,
        orElse: () => const EspChip('unknown', '未知芯片', null),
      );
}

/// 波特率候选（与原版一致，高速模式开/关决定默认值）。
const List<int> kBaudRates = <int>[115200, 230400, 460800, 576000, 921600, 1152000];

class UsbDeviceInfo {
  final String deviceName;
  final int vendorId;
  final int productId;
  final String driverName;
  final bool hasPermission;
  const UsbDeviceInfo({
    required this.deviceName,
    required this.vendorId,
    required this.productId,
    required this.driverName,
    required this.hasPermission,
  });

  factory UsbDeviceInfo.fromMap(Map<Object?, Object?> m) => UsbDeviceInfo(
        deviceName: m['deviceName'] as String? ?? '',
        vendorId: (m['vendorId'] as num?)?.toInt() ?? 0,
        productId: (m['productId'] as num?)?.toInt() ?? 0,
        driverName: m['driverName'] as String? ?? '',
        hasPermission: m['hasPermission'] as bool? ?? false,
      );

  String get vidPid =>
      'VID:PID ${vendorId.toRadixString(16).toUpperCase().padLeft(4, '0')}:${productId.toRadixString(16).toUpperCase().padLeft(4, '0')}';
}

enum FirmwareKind { merged, app, unknown }

class FirmwareFile {
  final String name;
  final List<int> bytes;
  int address;
  FirmwareKind kind;

  FirmwareFile({
    required this.name,
    required this.bytes,
    required this.address,
    this.kind = FirmwareKind.unknown,
  });

  int get size => bytes.length;

  /// 只用于 UI 展示，不参与烧录。
  String get sizeText {
    const kb = 1024;
    if (size < kb * 10) return '$size B';
    if (size < kb * 1024) return '${(size / kb).toStringAsFixed(1)} KB';
    return '${(size / kb / kb).toStringAsFixed(2)} MB';
  }
}

class FlashTarget {
  final FirmwareFile file;
  final int address;
  const FlashTarget(this.file, this.address);
}

class FlashConfig {
  final int baudRate;
  final String chip;
  final String flashFreq;
  final String flashMode;
  final String flashSize;
  final bool eraseFirst;
  final bool resetAfter;
  final bool stub;
  final bool compress;

  const FlashConfig({
    required this.baudRate,
    this.chip = 'auto',
    this.flashFreq = '40m',
    this.flashMode = 'dio',
    this.flashSize = 'detect',
    this.eraseFirst = false,
    this.resetAfter = true,
    this.stub = true,
    this.compress = true,
  });

  FlashConfig copyWith({
    int? baudRate,
    String? chip,
    String? flashFreq,
    String? flashMode,
    String? flashSize,
    bool? eraseFirst,
    bool? resetAfter,
    bool? stub,
    bool? compress,
  }) =>
      FlashConfig(
        baudRate: baudRate ?? this.baudRate,
        chip: chip ?? this.chip,
        flashFreq: flashFreq ?? this.flashFreq,
        flashMode: flashMode ?? this.flashMode,
        flashSize: flashSize ?? this.flashSize,
        eraseFirst: eraseFirst ?? this.eraseFirst,
        resetAfter: resetAfter ?? this.resetAfter,
        stub: stub ?? this.stub,
        compress: compress ?? this.compress,
      );
}

class FlashProgress {
  final String stage;
  final int done;
  final int total;
  final double bytesPerSecond;
  const FlashProgress(this.stage, this.done, this.total, this.bytesPerSecond);

  double? get fraction => total > 0 ? done / total : null;
}
