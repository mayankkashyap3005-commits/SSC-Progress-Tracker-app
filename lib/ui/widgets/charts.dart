import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'common.dart';

class Slice {
  final double value;
  final Color color;
  const Slice(this.value, this.color);
}

/// Pie (hole = 0) or donut chart.
class PieChart extends StatelessWidget {
  final List<Slice> slices;
  final double size, hole;
  final Widget? center;
  const PieChart(this.slices, {super.key, this.size = 160, this.hole = 0, this.center});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: Size(size, size), painter: _PiePainter(slices, hole, P.card, P.light ? const Color(0xFFE6E9F0) : const Color(0xFF2C2C36))),
          if (center != null) center!,
        ]),
      );
}

class _PiePainter extends CustomPainter {
  final List<Slice> s;
  final double hole;
  final Color gap, empty;
  _PiePainter(this.s, this.hole, this.gap, this.empty);
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final total = s.fold<double>(0, (a, b) => a + b.value);
    final rect = Rect.fromCircle(center: c, radius: r);
    if (total <= 0) {
      canvas.drawCircle(c, r, Paint()..color = empty);
    } else {
      var a = -pi / 2;
      for (final x in s) {
        if (x.value <= 0) continue;
        final sweep = 2 * pi * x.value / total;
        canvas.drawArc(rect, a, sweep, true, Paint()..color = x.color);
        if (s.where((e) => e.value > 0).length > 1) {
          canvas.drawLine(c, c + Offset(cos(a), sin(a)) * r, Paint()
            ..color = gap
            ..strokeWidth = 2);
        }
        a += sweep;
      }
    }
    if (hole > 0) canvas.drawCircle(c, hole, Paint()..color = gap);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class Ring extends StatelessWidget {
  final double value; // 0..n (can exceed 1)
  final double size, stroke;
  final List<Color> colors;
  final Widget? center;
  const Ring(this.value, {super.key, this.size = 130, this.stroke = 12, this.colors = const [Color(0xFFEC4899), Color(0xFFA855F7)], this.center});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(size: Size(size, size), painter: _RingPainter(value, stroke, colors, P.light ? const Color(0xFFE6E9F0) : const Color(0xFF2C2C36))),
          if (center != null) center!,
        ]),
      );
}

class _RingPainter extends CustomPainter {
  final double v, stroke;
  final List<Color> colors;
  final Color bg;
  _RingPainter(this.v, this.stroke, this.colors, this.bg);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    canvas.drawArc(rect, 0, 2 * pi, false, Paint()
      ..color = bg
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke);
    final sweep = 2 * pi * v.clamp(0, 1);
    if (sweep <= 0) return;
    final p = Paint()
      ..shader = SweepGradient(colors: colors.length == 1 ? [colors[0], colors[0]] : colors, transform: const GradientRotation(-pi / 2)).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(rect, -pi / 2, sweep, false, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class BarDatum {
  final String label;
  final double value;
  final Color color;
  final String? top;
  final bool highlight;
  const BarDatum(this.label, this.value, this.color, {this.top, this.highlight = false});
}

class BarChart extends StatelessWidget {
  final List<BarDatum> data;
  final double height;
  final double? maxValue, targetLine;
  final String? targetLabel;
  final bool grid;
  const BarChart(this.data, {super.key, this.height = 160, this.maxValue, this.targetLine, this.targetLabel, this.grid = false});
  @override
  Widget build(BuildContext context) {
    final mx = max(maxValue ?? 0, data.fold<double>(0, (a, b) => max(a, b.value))) * 1.0;
    final m = mx <= 0 ? 1.0 : mx;
    return SizedBox(
      height: height + 38,
      child: Builder(builder: (ctx) {
        final barH = height;
        return Stack(children: [
          if (targetLine != null && targetLine! <= m)
            Positioned(
              left: 0, right: 0,
              top: 18 + barH - barH * targetLine! / m,
              child: CustomPaint(size: const Size(double.infinity, 1), painter: _DashLine(const Color(0xFFC084FC))),
            ),
          if (targetLine != null && targetLine! <= m && targetLabel != null)
            Positioned(
              right: 0,
              top: 18 + barH - barH * targetLine! / m - 17,
              child: Text(targetLabel!, style: ts(10, w: FontWeight.w700, c: const Color(0xFFC084FC))),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final d in data)
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (d.top != null) Text(d.top!, style: ts(11, c: P.muted, w: FontWeight.w600)),
                  const SizedBox(height: 3),
                  Container(
                    height: max(2, barH * d.value / m),
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    constraints: const BoxConstraints(maxWidth: 44),
                    decoration: BoxDecoration(
                      color: d.color,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      border: d.highlight ? Border.all(color: const Color(0xFFC4B5FD), width: 2) : null,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(d.label, style: ts(11, c: d.highlight ? P.text : P.muted, w: d.highlight ? FontWeight.w700 : FontWeight.w400)),
                ]),
              ),
          ]),
        ]);
      }),
    );
  }
}

class _DashLine extends CustomPainter {
  final Color c;
  _DashLine(this.c);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = c
      ..strokeWidth = 1.3;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + 6, 0), p);
      x += 11;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Simple line chart with horizontal reference lines.
class LineChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final List<Color> dotColors;
  final List<(double, Color, String)> refs;
  final double height, minV, maxV;
  const LineChart(this.values, this.labels, this.dotColors, {super.key, this.refs = const [], this.height = 150, required this.minV, required this.maxV});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(double.infinity, height), painter: _LinePainter(values, labels, dotColors, refs, minV, maxV, P.muted, P.card, P.text));
}

class _LinePainter extends CustomPainter {
  final List<double> v;
  final List<String> l;
  final List<Color> dc;
  final List<(double, Color, String)> refs;
  final double lo, hi;
  final Color muted, card, text;
  _LinePainter(this.v, this.l, this.dc, this.refs, this.lo, this.hi, this.muted, this.card, this.text);

  void _txt(Canvas c, String s, Offset o, {double size = 10, Color? color, bool center = false, bool right = false}) {
    final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Inter', fontSize: size, color: color ?? muted)), textDirection: TextDirection.ltr)..layout();
    var off = o;
    if (center) off = o - Offset(tp.width / 2, 0);
    if (right) off = o - Offset(tp.width, 0);
    tp.paint(c, off);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const left = 34.0, bottom = 22.0, top = 14.0;
    final w = size.width - left - 10, h = size.height - bottom - top;
    double py(double x) => top + (hi - x) / (hi - lo) * h;
    double px(int i) => left + (v.length <= 1 ? w / 2 : i * w / (v.length - 1));
    for (final (val, col, name) in refs) {
      final y = py(val);
      var x = left;
      final p = Paint()
        ..color = col.withValues(alpha: .7)
        ..strokeWidth = 1;
      while (x < left + w) {
        canvas.drawLine(Offset(x, y), Offset(x + 5, y), p);
        x += 10;
      }
      _txt(canvas, name, Offset(left + 4, y - 13));
    }
    for (final t in [lo + (hi - lo) * .25, lo + (hi - lo) * .75]) {
      _txt(canvas, t.round().toString(), Offset(left - 6, py(t) - 6), right: true);
    }
    if (v.isEmpty) return;
    final path = Path()..moveTo(px(0), py(v[0]));
    for (var i = 1; i < v.length; i++) {
      path.lineTo(px(i), py(v[i]));
    }
    canvas.drawPath(path, Paint()
      ..color = const Color(0xFF338CED)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke);
    for (var i = 0; i < v.length; i++) {
      canvas.drawCircle(Offset(px(i), py(v[i])), 5, Paint()..color = card);
      canvas.drawCircle(Offset(px(i), py(v[i])), 4, Paint()..color = dc[i]);
      _txt(canvas, l[i], Offset(px(i), size.height - 14), center: true);
    }
    _txt(canvas, v.last.round().toString(), Offset(px(v.length - 1), py(v.last) - 18), color: text, size: 11, center: true);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
