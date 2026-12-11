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

/// Stock-style area chart: a line with a soft fill, tap/drag to read a point.
class StockChart extends StatefulWidget {
  final List<double> values; // hours
  final List<String> labels; // one per value (dates)
  final double? target;
  final Color color;
  final double height;
  const StockChart(this.values, this.labels, {super.key, this.target, this.color = const Color(0xFF22C55E), this.height = 190});
  @override
  State<StockChart> createState() => _StockChartState();
}

class _StockChartState extends State<StockChart> {
  int? sel;
  @override
  Widget build(BuildContext context) {
    final v = widget.values;
    final i = sel != null && sel! < v.length ? sel! : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 20,
        child: i == null
            ? Text('Graph pe ungli rakh ke din dekho', style: ts(11, c: P.muted))
            : Text('${widget.labels[i]}  ·  ${fmtH(v[i])}', style: ts(12.5, w: FontWeight.w700)),
      ),
      const SizedBox(height: 6),
      LayoutBuilder(builder: (c, box) {
        void pickAt(Offset p) {
          if (v.isEmpty) return;
          final x = (p.dx / box.maxWidth * (v.length - 1)).round().clamp(0, v.length - 1);
          setState(() => sel = x);
        }

        return GestureDetector(
          onTapDown: (d) => pickAt(d.localPosition),
          onHorizontalDragUpdate: (d) => pickAt(d.localPosition),
          onHorizontalDragEnd: (_) {},
          child: CustomPaint(
            size: Size(box.maxWidth, widget.height),
            painter: _StockPainter(v, widget.target, widget.color, i, P.muted, P.border),
          ),
        );
      }),
      const SizedBox(height: 4),
      if (widget.labels.isNotEmpty)
        Row(children: [
          Text(widget.labels.first, style: ts(10, c: P.muted)),
          const Spacer(),
          Text(widget.labels.last, style: ts(10, c: P.muted)),
        ]),
    ]);
  }
}

String fmtH(double h) {
  final m = (h * 60).round();
  final hh = m ~/ 60, mm = m % 60;
  if (hh == 0) return '${mm}m';
  return mm == 0 ? '${hh}h' : '${hh}h ${mm}m';
}

class _StockPainter extends CustomPainter {
  final List<double> v;
  final double? target;
  final Color c, muted, grid;
  final int? sel;
  _StockPainter(this.v, this.target, this.c, this.sel, this.muted, this.grid);

  @override
  void paint(Canvas canvas, Size s) {
    if (v.isEmpty) return;
    final mx = max(1.0, max(v.reduce(max), target ?? 0) * 1.15);
    const top = 6.0, bottom = 4.0, left = 0.0;
    final h = s.height - top - bottom;
    Offset pt(int i) => Offset(left + (v.length == 1 ? s.width / 2 : i * (s.width - left) / (v.length - 1)), top + h - h * v[i] / mx);
    // grid
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final y = top + h * k / 3;
      canvas.drawLine(Offset(0, y), Offset(s.width, y), gp);
    }
    final tp = TextPainter(textDirection: TextDirection.ltr);
    tp.text = TextSpan(text: '${mx.round()}h', style: TextStyle(fontSize: 9.5, color: muted, fontFamily: 'Inter'));
    tp.layout();
    tp.paint(canvas, const Offset(2, top));
    // target
    if (target != null && target! <= mx) {
      final y = top + h - h * target! / mx;
      final dp = Paint()
        ..color = const Color(0xFFC084FC)
        ..strokeWidth = 1.2;
      for (var x = 0.0; x < s.width; x += 9) {
        canvas.drawLine(Offset(x, y), Offset(x + 5, y), dp);
      }
    }
    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      final a = pt(i - 1), b = pt(i);
      final mid = (a.dx + b.dx) / 2;
      line.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final area = Path.from(line)
      ..lineTo(pt(v.length - 1).dx, top + h)
      ..lineTo(pt(0).dx, top + h)
      ..close();
    canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withValues(alpha: .38), c.withValues(alpha: .02)])
              .createShader(Rect.fromLTWH(0, top, s.width, h)));
    canvas.drawPath(
        line,
        Paint()
          ..color = c
          ..strokeWidth = 2.2
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round);
    final last = pt(v.length - 1);
    canvas.drawCircle(last, 4, Paint()..color = c);
    if (sel != null) {
      final p = pt(sel!);
      canvas.drawLine(Offset(p.dx, top), Offset(p.dx, top + h), Paint()
        ..color = muted
        ..strokeWidth = 1);
      canvas.drawCircle(p, 5.5, Paint()..color = c);
      canvas.drawCircle(p, 2.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
