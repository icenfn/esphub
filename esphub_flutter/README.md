# ESPhub（Flutter 版）

原版 ESPhub（Kotlin / Compose，包名 `io.esphub.app`）的 Flutter 重写。
版本号 **0.2.0**（`version: 0.2.0+2`，versionCode 2）。

## 六项改造对照

| # | 要求 | 实现位置 |
|---|------|----------|
| 1 | 重新设计 app 图标，不复用原版闪电标志 | `tools_icons/make_icon.py` 生成 `android/app/src/main/res/mipmap-*/ic_launcher{,_round}.png`：深绿渐变圆角底 + 薄荷色 4×4 引脚芯片 + 深色 die + 向下写入箭头 + 底部总线条 |
| 2 | Flutter 重写，原生能力走平台通道 / 开源库；继续不要广告、Premium、匿名统计、OTA、更新说明弹窗 | 全部 UI 在 `lib/`；USB 串口 `android/.../UsbSerialPlugin.kt` + `usb-serial-for-android`；文件选择与系统分享 `FilePickPlugin.kt`（自研通道，见"依赖取舍"）；`AndroidManifest.xml` 无 `INTERNET` / `AD_ID` / `BILLING` 权限，代码里也没有统计、OTA、更新弹窗的入口 |
| 3 | GitHub workflow 改 Flutter 打包，只出 APK；Windows / Linux 任务写好但默认不触发 | `.github/workflows/release.yml`（`flutter build apk --release` + `apksigner verify --print-certs` + `aapt2 dump badging`）；`.github/workflows/windows.yml`、`.github/workflows/linux.yml` 只有 `workflow_dispatch`，且 job 上有 `if: ${{ false }}` 双重关闭 |
| 4 | 设置页删「高级模式」及相关代码；「其他」改名「关于」；关于拆成 版本 / 开源许可 / 隐私协议；新增主题色设置 | `lib/ui/settings_page.dart`（无高级模式，原先被它门控的 SPI 频率 / SPI 模式 / Flash 容量 / 擦除 / 重启策略常驻显示）；`lib/ui/about_pages.dart` 三个独立页面；`lib/ui/color_page.dart` 常用色预设 + 自绘 HSV 取色器 + 跟随壁纸 |
| 5 | 首页烧录 / 导出 / 监视器放进可左右滑动的 PageView，与底部导航联动；页面内图标全部换掉 | `lib/ui/shell.dart`：`PageView` + `NavigationBar` 双向联动；页内图标换成 `developer_board` / `sd_card` / `graphic_eq` / `memory` / `cable` / `playlist_add` / `rocket_launch` / `save` / `ios_share` / `delete_sweep` / `sync` 等，不再出现原版的下载箭头、上传箭头、眼睛、链条、USB 三叉、时钟 |
| 6 | 带「高速模式 + 固件压缩」的页面：高速模式上方加芯片型号选择（auto + 原版全部型号）；高速模式关闭时固件压缩同步置为关闭且禁用，重开后恢复 | `lib/ui/flash_page.dart`（芯片下拉在高速模式之上，`Chip.all` = auto + esp32 / s2 / s3 / c2 / c3 / c5 / c6 / h2 / h4 / p4 / esp8266）；`lib/data/settings.dart::setStubMode` 关高速时记下并置 `compress=false`、`compressEnabled` 变 false 使开关禁用，重开时还原 |

导出页（`lib/ui/dump_page.dart`）按原版只带高速模式与波特率，没有固件压缩那一行，因此不受第 6 项联动约束；额外加了芯片型号下拉以保持一致。

## 依赖取舍（重要）

- **不使用 `file_picker` / `share_plus`**：`file_picker` 的 Android 端（`android_file_picker`）依赖 `jni` / `jni_flutter`，
  会连带要求下载整个 Android NDK（约 2GB），构建环境不允许。改为自研平台通道 `lib/core/file_picker_lite.dart`
  ↔ `android/.../FilePickPlugin.kt`（`OpenMultipleDocuments` + `FileProvider` + `ACTION_SEND`）。
- **锁定 `path_provider_android: 2.2.15` / `shared_preferences_android: 2.3.4`**：
  这两个包的新版本同样改用 `jni`，会拉 NDK。旧版本是纯 Java 平台通道，功能一致。见 `pubspec.yaml` 的 `dependency_overrides`。
- **不使用 `flutter_colorpicker`**：该包已停止维护，取色器自绘（`lib/ui/color_page.dart` 里的 `_HsvPicker`）。
- **不使用 `DynamicColorBuilder`**：`dynamic_color` 2.1.0 的 builder 签名已迁到 `package:material_ui` 的 `Widget` 类型，
  与 `package:flutter/material` 混用会类型不兼容。改为直接调 `DynamicColorPlugin.getAccentColor()`
  （返回 `dart:ui` 的 `Color`），拿不到（Android 12 以下）就回落到主题色并提示。

## 已知限制

1. **stub 与固件压缩没有真正实现**。`stubMode` / `compress` 只作为偏好持久化并驱动 UI 联动，
   线上协议始终是 ESP ROM bootloader 原生的 `FLASH_BEGIN / FLASH_WRITE / FLASH_END`。
   这一点与原版行为一致（原版同样没有打包 bootloader stub），但界面上的措辞容易让人误以为有效，
   已在 `high_speed_hint` / `compress_hint` 文案里写明。
2. **导出（读 flash）不可用**：ROM bootloader 不提供读 flash 命令，需要 stub。
   `EspFlasher.readFlash()` 直接抛出说明性错误，不会假装成功。
3. **真机未验证**：构建环境没有 USB 设备也没有模拟器，烧录 / 串口时序 / 壁纸取色都未在真机上跑过。
4. **签名与原版不同**：`keystore/esphub.jks` 是本仓库新生成的固定密钥（alias `esphub`，store/key 口令均为 `esphubci`）。
   装过旧版 ESPhub 的机器**必须先卸载**才能安装本包。
5. 桌面端（Windows / Linux）保留代码但平台通道未实现，`PlatformFiles` 在非 Android 上抛 `UnsupportedError`。

## 本地构建

```bash
flutter pub get
flutter build apk --release          # 产物：build/app/outputs/flutter-apk/app-release.apk
# 复核签名与清单
$ANDROID_HOME/build-tools/36.0.0/apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump badging build/app/outputs/flutter-apk/app-release.apk | head
```

要求：Flutter 3.50.1（Dart 3.14.0）、Android SDK platform 36 + build-tools 36、JDK 17。
`flutter build` 会按 `pubspec.yaml` 写入 `version: 0.2.0+2`，即 versionName `0.2.0` / versionCode `2`。

## 目录

```
lib/core/       SLIP 编解码、esptool 协议、固件解析、USB 串口通道、监视器、文件通道
lib/data/       SharedPreferences 偏好（含主题色、高速/压缩联动、历史）
lib/ui/         页面与组件（shell = PageView + NavigationBar）
lib/l10n.dart   中英文案表
android/        Flutter 模板 + 两个自研平台通道插件 + 新图标 + 固定 keystore
tools_icons/    纯 stdlib 的图标生成脚本（不依赖 PIL）
.github/        release（APK only）/ windows / linux（默认不触发）
```
