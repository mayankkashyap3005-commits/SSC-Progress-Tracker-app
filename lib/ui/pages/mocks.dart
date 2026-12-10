import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'mistakes.dart';

num scoreOf(Doc m) => (m['score'] ?? 0) as num;
num totalOf(Doc m) => (m['total'] ?? store.s<num>('mockTotal', 200)) as num;

class MocksPage extends StatefulWidget {
  const MocksPage({super.key});
  @override
  State<MocksPage> createState() => _MocksPageState();
}

class _MocksPageState extends State<MocksPage> {
  int type = 0; // 0 mock, 1 pyq
  String get t => type == 0 ? 'mock' : 'pyq';

  @override
  Widget build(BuildContext context) {
    watch(context);
    final l = mocks(type: t);
    final cl = cutoffs();
    final scores = l.map(scoreOf).toList();
    final best = scores.isEmpty ? null : scores.reduce(max);
    final avg = scores.isEmpty ? null : scores.reduce((a, b) => a + b) / scores.length;
    final last = scores.isEmpty ? null : scores.last;
    final nl = last == null ? null : nextLevel(last);
    final weak = type == 0 ? weakSection() : null;
    return PageBody([
      PageHeader('🗺️ Mock Journey', subtitle: 'Har mock ek point · cutoffs: ${cl.map((c) => '${c['name']} ${c['min']}').join(' · ')}', actions: [
        SizedBox(width: 190, child: Seg(const ['Mocks', 'PYQ'], type, (i) => setState(() => type = i))),
        Btn('+ ${type == 0 ? 'Mock' : 'PYQ'} add', onTap: () => mockDialog(context, type: t)),
      ]),
      RGrid([
        _stat('Best', best == null ? '-' : '$best', best == null ? null : _lvlColor(best)),
        _stat('Average', avg == null ? '-' : avg.toStringAsFixed(1), avg == null ? null : _lvlColor(avg)),
        _stat('Last', last == null ? '-' : '$last', last == null ? null : _lvlColor(last)),
        _stat('Total ${type == 0 ? 'mocks' : 'PYQ'}', '${l.length}', null),
      ], breakpoint: 600),
      if (last != null && nl != null) Alert('🎯 Agla padav: ${nl['name']} · ${(nl['min'] as num) - last} marks aur chahiye (last score $last).', color: P.accent),
      if (last != null && nl == null && cl.isNotEmpty) Alert('🏆 Last mock mein ${cl.last['name']} level! Isko maintain rakho.', color: cGreen),
      if (weak != null) Alert('⚠️ Weak section: $weak · pichle 3 mocks ka avg ${weakSectionAvg(weak).toStringAsFixed(1)} marks. Isko zyada time do.', color: cRed),
      SCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('Journey road', trailing: Btn('Cutoffs badlo', ghost: true, small: true, onTap: () => Shell.of(context)?.go(6))),
        if (l.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 30), child: Center(child: Text('Pehla ${type == 0 ? 'mock' : 'PYQ'} add karo, safar shuru hoga 🚩', style: ts(13, c: P.muted))))
        else
          RoadMap(l, onTap: (m) => showMockDetail(context, m)),
      ])),
      if (l.length >= 2)
        SCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H3('Score trend'),
          LineChart([for (final s in scores) s.toDouble()], [for (var i = 0; i < l.length; i++) '${i + 1}'], [for (final s in scores) _lvlColor(s)],
              refs: [for (var i = 1; i < cl.length; i++) ((cl[i]['min'] as num).toDouble(), cutoffColor(i, cl.length), '${cl[i]['name']}')],
              minV: scoreRange(l).$1, maxV: scoreRange(l).$2),
        ])),
      SCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H3('Saare attempts'),
        if (l.isEmpty) Text('Kuch nahi abhi', style: ts(12, c: P.muted)),
        for (final m in l.reversed)
          InkWell(
            onTap: () => showMockDetail(context, m),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: _lvlColor(scoreOf(m)), shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${m['name']}', style: ts(13.5, w: FontWeight.w600)),
                  Text('${parseDate(m['date']) == null ? '' : fmtDateLong(parseDate(m['date'])!)}${m['year'] != null ? ' · PYQ ${m['year']}' : ''}', style: ts(11, c: P.muted)),
                ])),
                Pill('${levelFor(scoreOf(m))?['name'] ?? ''}', _lvlColor(scoreOf(m))),
                const SizedBox(width: 10),
                Text('${scoreOf(m)}/${totalOf(m)}', style: ts(14, w: FontWeight.w800)),
              ]),
            ),
          ),
      ])),
    ]);
  }

  Widget _stat(String k, String v, Color? c) => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: ts(11.5, c: P.muted)),
          const SizedBox(height: 4),
          Text(v, style: ts(24, w: FontWeight.w800, c: c)),
        ]),
      );
}

/// Visible score range for charts: tight around scores and cutoffs.
(double, double) scoreRange(List<Doc> items) {
  final total = store.s<num>('mockTotal', 200).toDouble();
  final vals = [for (final m in items) scoreOf(m).toDouble(), for (final c in cutoffs().skip(1)) (c['min'] as num).toDouble()];
  if (vals.isEmpty) return (0, total);
  final lo = max(0.0, ((vals.reduce(min) - 20) / 10).floor() * 10.0);
  final hi = min(total, ((vals.reduce(max) + 20) / 10).ceil() * 10.0);
  return (lo, hi <= lo ? lo + 10 : hi);
}

Color _lvlColor(num s) => cutoffColor(levelIndex(s), cutoffs().length);

/// Winding road: x = attempt order, y = score. Cutoff lines across.
class RoadMap extends StatelessWidget {
  final List<Doc> items;
  final ValueChanged<Doc> onTap;
  const RoadMap(this.items, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (lo, hi) = scoreRange(items);
    double yOf(num v, double h) => h - 30 - ((v.toDouble().clamp(lo, hi) - lo) / (hi - lo)) * (h - 70);
    final cl = cutoffs();
    return LayoutBuilder(builder: (c, box) {
      const h = 280.0;
      final minW = max(box.maxWidth, items.length * 70.0 + 80);
      List<Offset> pts(double w) => [
            for (var i = 0; i < items.length; i++)
              Offset(70 + (items.length == 1 ? (w - 120) / 2 : i * (w - 120) / (items.length - 1)), yOf(scoreOf(items[i]), h))
          ];
      final p = pts(minW);
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: GestureDetector(
          onTapUp: (d) {
            for (var i = 0; i < p.length; i++) {
              if ((p[i] - d.localPosition).distance < 24) onTap(items[i]);
            }
          },
          child: CustomPaint(
            size: Size(minW, h),
            painter: _RoadPainter(p, [for (final m in items) scoreOf(m)], [for (final m in items) _lvlColor(scoreOf(m))],
                [for (var i = 1; i < cl.length; i++) (yOf(cl[i]['min'] as num, h), cutoffColor(i, cl.length), '${cl[i]['name']} ${cl[i]['min']}')],
                P.light ? const Color(0xFFD9DEE8) : const Color(0xFF30303A), P.muted, P.card, P.text),
          ),
        ),
      );
    });
  }
}

class _RoadPainter extends CustomPainter {
  final List<Offset> p;
  final List<num> scores;
  final List<Color> colors;
  final List<(double, Color, String)> lines;
  final Color road, muted, card, text;
  _RoadPainter(this.p, this.scores, this.colors, this.lines, this.road, this.muted, this.card, this.text);

  @override
  void paint(Canvas canvas, Size size) {
    // cutoff lines
    for (final (y, c, label) in lines) {
      final paint = Paint()
        ..color = c.withValues(alpha: .55)
        ..strokeWidth = 1.2;
      for (var x = 0.0; x < size.width; x += 10) {
        canvas.drawLine(Offset(x, y), Offset(x + 5, y), paint);
      }
      _text(canvas, label, Offset(6, y - 16), c, 10.5, bold: true);
    }
    // road
    final start = Offset(14, p.isEmpty ? size.height - 20 : min(size.height - 14, p.first.dy + 40));
    final path = Path()..moveTo(start.dx, start.dy);
    var prev = start;
    for (final q in p) {
      final mid = (prev.dx + q.dx) / 2;
      path.cubicTo(mid, prev.dy, mid, q.dy, q.dx, q.dy);
      prev = q;
    }
    canvas.drawPath(path, Paint()
      ..color = road
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round);
    final dash = Paint()
      ..color = muted.withValues(alpha: .7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 7), dash);
        d += 16;
      }
    }
    canvas.drawCircle(start, 6, Paint()..color = muted);
    for (var i = 0; i < p.length; i++) {
      canvas.drawCircle(p[i], 13, Paint()..color = card);
      canvas.drawCircle(p[i], 11, Paint()..color = colors[i]);
      _text(canvas, '${i + 1}', p[i] - const Offset(0, 6.5), Colors.white, 10, center: true, bold: true);
      _text(canvas, '${scores[i]}', p[i] - const Offset(0, 30), text, 12, center: true, bold: true);
    }
  }

  void _text(Canvas c, String s, Offset at, Color col, double size, {bool center = false, bool alignRight = false, bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: 'Inter', fontSize: size, color: col, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.ltr,
    )..layout();
    var o = at;
    if (center) o = at - Offset(tp.width / 2, 0);
    if (alignRight) o = at - Offset(tp.width, 0);
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

Future<void> mockDialog(BuildContext context, {Doc? m, String type = 'mock'}) async {
  final total = store.s<num>('mockTotal', 200);
  final name = TextEditingController(text: m?['name'] ?? (type == 'pyq' ? 'PYQ ' : 'Mock ${mocks(type: 'mock').length + 1}'));
  final year = TextEditingController(text: '${m?['year'] ?? ''}');
  final tot = TextEditingController(text: '${m?['total'] ?? total}');
  final secs = (m?['sections'] as Map?) ?? {};
  final ctl = {
    for (final s in sectionNames)
      s: (TextEditingController(text: '${(secs[s] as Map?)?['marks'] ?? ''}'), TextEditingController(text: '${(secs[s] as Map?)?['max'] ?? (total / 4).round()}'))
  };
  final score = TextEditingController(text: m == null ? '' : '${m['score']}');
  var date = parseDate(m?['date']) ?? today();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      num secSum() => ctl.values.fold<num>(0, (a, e) => a + (num.tryParse(e.$1.text) ?? 0));
      return AlertDialog(
        title: Text(m == null ? (type == 'pyq' ? 'PYQ add karo' : 'Mock add karo') : 'Edit', style: ts(16, w: FontWeight.w700)),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: name, decoration: const InputDecoration(hintText: 'Naam (jaise: Testbook Mock 5)')),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final d = await showDatePicker(context: c, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2035));
                      if (d != null) set(() => date = d);
                    },
                    child: InputDecorator(decoration: const InputDecoration(), child: Text('📅 ${fmtDateLong(date)}', style: ts(13))),
                  ),
                ),
                if ((m?['type'] ?? type) == 'pyq') ...[
                  const SizedBox(width: 8),
                  SizedBox(width: 100, child: TextField(controller: year, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Saal'))),
                ],
              ]),
              const SizedBox(height: 12),
              const Lab('Section-wise marks (optional) · marks / max'),
              for (final s in sectionNames)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(children: [
                    Expanded(child: Text(s, style: ts(12.5))),
                    SizedBox(width: 70, child: TextField(controller: ctl[s]!.$1, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => set(() {}), decoration: const InputDecoration(hintText: 'marks'))),
                    const Text('  /  '),
                    SizedBox(width: 60, child: TextField(controller: ctl[s]!.$2, keyboardType: TextInputType.number)),
                  ]),
                ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: score, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(hintText: secSum() > 0 ? 'Total score (sections se: ${secSum()})' : 'Total score'))),
                const Text('  /  '),
                SizedBox(width: 70, child: TextField(controller: tot, keyboardType: TextInputType.number)),
              ]),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      );
    }),
  );
  if (ok != true) return;
  final sections = <String, dynamic>{};
  num sum = 0;
  for (final e in ctl.entries) {
    final mk = num.tryParse(e.value.$1.text);
    if (mk != null) {
      sections[e.key] = {'marks': mk, 'max': num.tryParse(e.value.$2.text) ?? 0};
      sum += mk;
    }
  }
  final sc = num.tryParse(score.text) ?? sum;
  final doc = {
    'name': name.text.trim().isEmpty ? 'Mock' : name.text.trim(),
    'date': dkey(date),
    'type': m?['type'] ?? type,
    'score': sc,
    'total': num.tryParse(tot.text) ?? total,
    'sections': sections,
    if (year.text.trim().isNotEmpty) 'year': year.text.trim(),
  };
  if (m == null) {
    store.add('mocks', doc);
    if (context.mounted) {
      final nb = checkBadges();
      final lv = levelFor(sc);
      toast(context, '${lv?['name'] ?? ''} level · $sc marks${nb.isNotEmpty ? ' · 🎉 Badge: ${nb.first['name']}' : ''}');
    }
  } else {
    store.update('mocks', m['id'], doc);
  }
}

void showMockDetail(BuildContext context, Doc m) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (c) => ListenableBuilder(
      listenable: store,
      builder: (c, _) {
        final cur = store.get('mocks', m['id']);
        if (cur == null) return const SizedBox(height: 80);
        final d = {...cur, 'id': m['id']};
        final secs = (d['sections'] as Map?) ?? {};
        final mistakes = store.all('mistakes', (x) => x['mockId'] == d['id']);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Text('${d['name']}', style: ts(18, w: FontWeight.w700))),
                  Pill('${levelFor(scoreOf(d))?['name'] ?? ''}', _lvlColor(scoreOf(d)), size: 12),
                ]),
                const SizedBox(height: 4),
                Text('${parseDate(d['date']) == null ? '' : fmtDateLong(parseDate(d['date'])!)} · ${scoreOf(d)}/${totalOf(d)}', style: ts(12.5, c: P.muted)),
                const SizedBox(height: 14),
                if (secs.isNotEmpty) ...[
                  const H3('Sections'),
                  for (final s in sectionNames)
                    if (secs[s] is Map)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(children: [
                          SizedBox(width: 130, child: Text(s, style: ts(12.5))),
                          Expanded(
                            child: Track(((secs[s]['marks'] ?? 0) as num) / max(1, ((secs[s]['max'] ?? 1) as num)),
                                ((secs[s]['marks'] ?? 0) as num) / max(1, ((secs[s]['max'] ?? 1) as num)) < .5 ? cRed : P.accent),
                          ),
                          SizedBox(width: 60, child: Text('${secs[s]['marks']}/${secs[s]['max']}', textAlign: TextAlign.right, style: ts(12, w: FontWeight.w700))),
                        ]),
                      ),
                ],
                const SizedBox(height: 6),
                H3('Is mock ki galtiyan (${mistakes.length})'),
                for (final x in mistakes) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('• ${x['question']}', style: ts(12.5), maxLines: 2, overflow: TextOverflow.ellipsis)),
                const SizedBox(height: 8),
                Btn('📕 Galti Mistake Notebook mein save karo', color: cPink, expand: true, onTap: () => mistakeDialog(c, mockId: d['id'])),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: Btn('Edit', ghost: true, expand: true, onTap: () => mockDialog(c, m: d))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Btn('Delete', color: cRed, expand: true, onTap: () async {
                      if (await confirm(c, 'Ye attempt delete karna hai?')) {
                        store.delete('mocks', d['id']);
                        if (c.mounted) Navigator.pop(c);
                      }
                    }),
                  ),
                ]),
              ]),
            ),
          ),
        );
      },
    ),
  );
}
