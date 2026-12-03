import 'package:flutter/material.dart';

import '../data/settings.dart';
import '../l10n.dart';
import 'theme.dart';
import 'widgets.dart';

/// 主题色设置：常用色预设 + 自绘 HSV 取色器 + 跟随壁纸（Android 12+，低版本回落）。
class ColorPage extends StatefulWidget {
  final AppSettings settings;
  const ColorPage({super.key, required this.settings});

  @override
  State<ColorPage> createState() => _ColorPageState();
}

class _ColorPageState extends State<ColorPage> {
  bool? _wallpaperAvailable;

  @override
  void initState() {
    super.initState();
    wallpaperAccent().then((Color? c) {
      if (mounted) setState(() => _wallpaperAvailable = c != null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final st = widget.settings;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('theme_color'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          SectionCard(
            title: s.t('preset_colors'),
            children: <Widget>[
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: <Widget>[
                  for (final argb in kPresetSeeds)
                    GestureDetector(
                      onTap: () => st.setPresetSeed(argb),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(argb),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: st.seedArgb == argb ? cs.onSurface : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: st.seedArgb == argb
                            ? Icon(Icons.check_rounded, color: Colors.white, size: 22)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.t('custom_picker'),
            children: <Widget>[_HsvPicker(seed: st.seedColor, onChanged: st.setSeed)],
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: s.t('follow_wallpaper'),
            children: <Widget>[
              LabeledRow(
                label: s.t('follow_wallpaper'),
                hint: _wallpaperAvailable == false ? s.t('wallpaper_unsupported') : s.t('wallpaper_hint'),
                control: Switch(
                  value: st.seedSource == SeedSource.wallpaper,
                  onChanged: (bool v) {
                    if (v && _wallpaperAvailable == false) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('wallpaper_unsupported'))));
                      return;
                    }
                    st.setSeedSource(v ? SeedSource.wallpaper : SeedSource.preset);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 自绘 HSV 取色器（不引 flutter_colorpicker —— 该包已停止维护）。
class _HsvPicker extends StatefulWidget {
  final Color seed;
  final ValueChanged<int> onChanged;
  const _HsvPicker({required this.seed, required this.onChanged});

  @override
  State<_HsvPicker> createState() => _HsvPickerState();
}

class _HsvPickerState extends State<_HsvPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.seed);

  @override
  void didUpdateWidget(covariant _HsvPicker old) {
    super.didUpdateWidget(old);
    if (old.seed != widget.seed) _hsv = HSVColor.fromColor(widget.seed);
  }

  @override
  Widget build(BuildContext context) {
    const double h = 200;
    return Column(
      children: <Widget>[
        SizedBox(
          height: h,
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  onPanUpdate: (DragUpdateDetails d) => setState(() {
                    _hsv = _hsv.withSaturation((d.localPosition.dx / h).clamp(0.0, 1.0)).withValue(1.0 - (d.localPosition.dy / h).clamp(0.0, 1.0));
                    widget.onChanged(_hsv.toColor().toARGB32());
                  }),
                  child: CustomPaint(painter: _SVPainter(_hsv.hue)),
                ),
              ),
              Positioned(
                left: (_hsv.saturation * h) - 9,
                top: ((1 - _hsv.value) * h) - 9,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    color: _hsv.toColor(),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Slider(
          min: 0,
          max: 360,
          value: _hsv.hue,
          activeColor: _hsv.toColor(),
          onChanged: (double v) {
            setState(() => _hsv = _hsv.withHue(v));
            widget.onChanged(_hsv.toColor().toARGB32());
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('#${_hsv.toColor().toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}'),
            Container(width: 34, height: 34, decoration: BoxDecoration(color: _hsv.toColor(), borderRadius: BorderRadius.circular(8))),
          ],
        ),
      ],
    );
  }
}

class _SVPainter extends CustomPainter {
  final double hue;
  _SVPainter(this.hue);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = HSVColor.fromAHSV(1, hue, 1, 1).toColor());
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: <Color>[Colors.white, Colors.transparent]).createShader(rect));
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: <Color>[Colors.transparent, Colors.black]).createShader(rect));
  }

  @override
  bool shouldRepaint(covariant _SVPainter old) => old.hue != hue;
}
