import 'dart:async';
import 'dart:io' if (dart.library.js_interop) '../../data/io_stub.dart';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../data/images.dart';
import '../../data/store.dart';
import '../../logic/rules.dart';
import '../shell.dart' show PageBody;
import '../theme.dart';
import '../widgets/common.dart';

// ---------------- data ----------------
/// Hour lines on the road (collection 'hourlines'): {label, hours, color, order}.
List<Doc> hourLines() {
  final l = store.all('hourlines');
  l.sort((a, b) => ((b['hours'] ?? 0) as num).compareTo((a['hours'] ?? 0) as num)); // highest first
  return l;
}

/// Two starting lines with fixed ids, so two phones don't make copies.
void seedHourLines() {
  if (store.raw()['hourlines']!.isNotEmpty) return;
  store.put('hourlines', 'hl_top', {'label': 'Toppers minimum', 'hours': 8, 'color': 0xFF0AAC23, '_u': 1}, fromRemote: true);
  store.put('hourlines', 'hl_low', {'label': 'Kam se kam', 'hours': 3, 'color': 0xFFEB6263, '_u': 1}, fromRemote: true);
}

/// Notes for a day (collection 'daynotes'): {date, kind: text|audio, text, audioId, durMs, mime, at}.
List<Doc> dayNotes(String date) {
  final l = store.all('daynotes', (n) => n['date'] == date);
  l.sort((a, b) => ((a['at'] ?? 0) as num).compareTo((b['at'] ?? 0) as num));
  return l;
}

Set<String> daysWithNotes() => {for (final n in store.all('daynotes')) '${n['date']}'};

const lineColors = [0xFF0AAC23, 0xFF338CED, 0xFFFBB315, 0xFF9887EF, 0xFFE8618C, 0xFFEB6263, 0xFF14B8A6, 0xFFFF8A4C];

/// Colour of a day's dot: top line crossed = green, below the lowest = red,
/// a middle line crossed = that line's colour, only the lowest crossed = amber.
Color dayColor(double hours, List<Doc> lines) {
  if (lines.isEmpty) return P.accent;
  for (var i = 0; i < lines.length; i++) {
    if (hours >= ((lines[i]['hours'] ?? 0) as num)) {
      if (i == 0) return cGreen;
      if (i == lines.length - 1) return cAmber;
      return Color(((lines[i]['color'] ?? 0xFF338CED) as num).toInt());
    }
  }
  return cRed;
}

String fmtDur(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

// ---------------- page ----------------
class RoadPage extends StatefulWidget {
  const RoadPage({super.key});
  @override
  State<RoadPage> createState() => _RoadPageState();
}

class _RoadPageState extends State<RoadPage> {
  int range = 1; // 2W, 1M, 3M, Sab

  List<DateTime> _days() {
    final t = today();
    int n;
    switch (range) {
      case 0:
        n = 14;
      case 1:
        n = 30;
      case 2:
        n = 90;
      default:
        final keys = store.all('logs').map((l) => parseDate(l['id'])).whereType<DateTime>().toList()..sort();
        n = keys.isEmpty ? 30 : max(7, daysBetween(keys.first, t) + 1);
        n = min(n, 400);
    }
    return [for (var i = n - 1; i >= 0; i--) t.subtract(Duration(days: i))];
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final days = _days();
    final hrs = [for (final d in days) minutesOn(dkey(d)) / 60];
    final lines = hourLines();
    final studied = hrs.where((h) => h > 0).toList();
    final avg = studied.isEmpty ? 0.0 : studied.reduce((a, b) => a + b) / studied.length;
    final best = hrs.isEmpty ? 0.0 : hrs.reduce(max);
    final top = lines.isEmpty ? null : lines.first;
    final above = top == null ? 0 : hrs.where((h) => h >= ((top['hours'] ?? 0) as num)).length;
    final noted = daysWithNotes();
    final recent = (noted.toList()..sort()).reversed.take(8).toList();
    return PageBody([
      PageHeader('🛣️ Padhai Road', subtitle: 'Roz kitne ghante padhe, road pe dekho. Kisi din pe tap karo = note ya audio', actions: [
        Btn('📏 Lines', small: true, ghost: true, onTap: () => linesSheet(context)),
      ]),
      Seg(const ['2 hafte', '1 mahina', '3 mahine', 'Sab'], range, (i) => setState(() => range = i)),
      SCard(
        padding: const EdgeInsets.fromLTRB(6, 14, 10, 10),
        child: HoursRoad(days: days, hours: hrs, lines: lines, noted: noted, onTap: (d) => openDay(context, d)),
      ),
      Row(children: [
        Expanded(child: _stat('Average', fmtMin((avg * 60).round()), P.accent)),
        const SizedBox(width: 8),
        Expanded(child: _stat('Best din', fmtMin((best * 60).round()), cGreen)),
        const SizedBox(width: 8),
        Expanded(child: _stat(top == null ? 'Top line' : '${top['label']} se upar', '$above din', cAmber)),
      ]),
      SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H3('🗒️ Din ki yaadein / galtiyan', trailing: GestureDetector(onTap: () => openDay(context, today()), child: Text('+ Aaj', style: ts(12, c: P.accent, w: FontWeight.w700)))),
          if (recent.isEmpty) Text('Abhi koi note nahi. Road pe kisi din ke dot pe tap karo aur likho ya bolo kyun peeche reh gaye.', style: ts(12.5, c: P.muted)),
          for (final k in recent) _noteRow(context, k),
        ]),
      ),
    ]);
  }

  Widget _noteRow(BuildContext context, String k) {
    final d = parseDate(k)!;
    final l = dayNotes(k);
    final texts = l.where((n) => n['kind'] == 'text').map((n) => '${n['text']}').toList();
    final audios = l.where((n) => n['kind'] == 'audio').length;
    final h = minutesOn(k) / 60;
    return InkWell(
      onTap: () => openDay(context, d),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 4, right: 10), decoration: BoxDecoration(color: dayColor(h, hourLines()), shape: BoxShape.circle)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${fmtDateLong(d)} · ${fmtMin(minutesOn(k))}', style: ts(13, w: FontWeight.w700)),
              if (texts.isNotEmpty) Text(texts.join(' · '), style: ts(12, c: P.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (audios > 0) Pill('🎤 $audios', P.accent),
        ]),
      ),
    );
  }

  Widget _stat(String label, String v, Color c) => SCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: ts(11, c: P.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(v, style: ts(18, w: FontWeight.w800, c: c)),
        ]),
      );
}

// ---------------- the road chart ----------------
class HoursRoad extends StatefulWidget {
  final List<DateTime> days;
  final List<double> hours;
  final List<Doc> lines;
  final Set<String> noted;
  final ValueChanged<DateTime> onTap;
  const HoursRoad({super.key, required this.days, required this.hours, required this.lines, required this.noted, required this.onTap});
  @override
  State<HoursRoad> createState() => _HoursRoadState();
}

class _HoursRoadState extends State<HoursRoad> {
  final _sc = ScrollController();
  static const h = 300.0, axisW = 34.0, step = 52.0, topPad = 34.0, botPad = 40.0;

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  double get maxH {
    final lineMax = widget.lines.fold<double>(0, (m, l) => max(m, ((l['hours'] ?? 0) as num).toDouble()));
    final dataMax = widget.hours.fold<double>(0, max);
    return max(4, (max(lineMax, dataMax) + 1).ceilToDouble());
  }

  double yOf(double v) => topPad + (1 - v / maxH) * (h - topPad - botPad);

  @override
  Widget build(BuildContext context) {
    final n = widget.days.length;
    final mh = maxH;
    final tick = mh <= 6 ? 1 : (mh <= 12 ? 2 : 3);
    return LayoutBuilder(builder: (c, box) {
      final w = max(box.maxWidth - axisW, n * step + 30);
      final pts = [for (var i = 0; i < n; i++) Offset(30 + i * step + step / 2 - (n * step + 30 < box.maxWidth - axisW ? 0 : 0), yOf(widget.hours[i]))];
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // fixed hours axis
        SizedBox(
          width: axisW,
          height: h,
          child: CustomPaint(painter: _AxisPainter([for (var v = 0; v <= mh; v += tick) (yOf(v.toDouble()), '${v}h')], P.muted)),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _sc,
            scrollDirection: Axis.horizontal,
            reverse: true, // opens at today (right end)
            child: GestureDetector(
              onTapUp: (d) {
                var best = -1;
                var bd = 1e9;
                for (var i = 0; i < pts.length; i++) {
                  final dx = (pts[i].dx - d.localPosition.dx).abs();
                  if (dx < bd) {
                    bd = dx;
                    best = i;
                  }
                }
                if (best >= 0 && bd < step / 2 + 4) widget.onTap(widget.days[best]);
              },
              child: CustomPaint(
                size: Size(w, h),
                painter: _HoursRoadPainter(
                  pts: pts,
                  hours: widget.hours,
                  days: widget.days,
                  colors: [for (final v in widget.hours) dayColor(v, widget.lines)],
                  hasNote: [for (final d in widget.days) widget.noted.contains(dkey(d))],
                  lines: [
                    for (final l in widget.lines)
                      (yOf(((l['hours'] ?? 0) as num).toDouble().clamp(0, mh)), Color(((l['color'] ?? 0xFF338CED) as num).toInt()), '${l['label']} · ${fmtH(((l['hours'] ?? 0) as num).toDouble())}')
                  ],
                  grid: [for (var v = 0; v <= mh; v += tick) yOf(v.toDouble())],
                  road: P.light ? const Color(0xFFD9DEE8) : const Color(0xFF30303A),
                  muted: P.muted,
                  card: P.card,
                  text: P.text,
                  border: P.border,
                ),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

String fmtH(double v) => v == v.roundToDouble() ? '${v.round()}h' : '${v.toStringAsFixed(1)}h';

class _AxisPainter extends CustomPainter {
  final List<(double, String)> ticks;
  final Color c;
  _AxisPainter(this.ticks, this.c);
  @override
  void paint(Canvas canvas, Size size) {
    for (final (y, s) in ticks) {
      final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Inter', fontSize: 10, color: c)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, Offset(size.width - tp.width - 6, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _AxisPainter o) => true;
}

class _HoursRoadPainter extends CustomPainter {
  final List<Offset> pts;
  final List<double> hours;
  final List<DateTime> days;
  final List<Color> colors;
  final List<bool> hasNote;
  final List<(double, Color, String)> lines;
  final List<double> grid;
  final Color road, muted, card, text, border;
  _HoursRoadPainter({
    required this.pts,
    required this.hours,
    required this.days,
    required this.colors,
    required this.hasNote,
    required this.lines,
    required this.grid,
    required this.road,
    required this.muted,
    required this.card,
    required this.text,
    required this.border,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = border.withValues(alpha: .5)
      ..strokeWidth = 1;
    for (final y in grid) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    // user lines
    for (final (y, c, label) in lines) {
      final paint = Paint()
        ..color = c.withValues(alpha: .8)
        ..strokeWidth = 1.6;
      for (var x = 0.0; x < size.width; x += 10) {
        canvas.drawLine(Offset(x, y), Offset(x + 6, y), paint);
      }
      // label repeats so it stays visible while scrolling
      for (var x = 6.0; x < size.width; x += 360) {
        _text(canvas, label, Offset(x, y - 17), c, 10.5, bold: true, bg: card);
      }
    }
    if (pts.isEmpty) return;
    // road
    final path = Path()..moveTo(pts.first.dx - 20, pts.first.dy);
    var prev = Offset(pts.first.dx - 20, pts.first.dy);
    for (final q in pts) {
      final mid = (prev.dx + q.dx) / 2;
      path.cubicTo(mid, prev.dy, mid, q.dy, q.dx, q.dy);
      prev = q;
    }
    canvas.drawPath(path, Paint()
      ..color = road
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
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
    final t = today();
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      final isToday = daysBetween(days[i], t) == 0;
      canvas.drawCircle(p, 11, Paint()..color = card);
      canvas.drawCircle(p, 9, Paint()..color = hours[i] > 0 ? colors[i] : muted.withValues(alpha: .5));
      if (isToday) {
        canvas.drawCircle(p, 13, Paint()
          ..color = text
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
      }
      if (hours[i] > 0) _text(canvas, fmtH((hours[i] * 10).round() / 10), p - const Offset(0, 28), text, 11, center: true, bold: true);
      if (hasNote[i]) {
        canvas.drawCircle(p + const Offset(9, -9), 6, Paint()..color = card);
        canvas.drawCircle(p + const Offset(9, -9), 4.5, Paint()..color = cAmber);
      }
      // x axis: day + month at month start / first
      final d = days[i];
      final y = size.height - 30;
      _text(canvas, isToday ? 'Aaj' : '${d.day}', Offset(p.dx, y), isToday ? text : muted, 10.5, center: true, bold: isToday);
      if (d.day == 1 || i == 0) _text(canvas, monthsShort[d.month - 1], Offset(p.dx, y + 14), muted, 9.5, center: true);
    }
  }

  void _text(Canvas c, String s, Offset at, Color col, double size, {bool center = false, bool bold = false, Color? bg}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: 'Inter', fontSize: size, color: col, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
      textDirection: TextDirection.ltr,
    )..layout();
    final o = center ? at - Offset(tp.width / 2, 0) : at;
    if (bg != null) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 4, o.dy - 1, tp.width + 8, tp.height + 2), const Radius.circular(6)), Paint()..color = bg.withValues(alpha: .85));
    }
    tp.paint(c, o);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ---------------- lines editor ----------------
Future<void> linesSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _LinesSheet(),
    );

class _LinesSheet extends StatelessWidget {
  const _LinesSheet();
  @override
  Widget build(BuildContext context) {
    watch(context);
    final l = hourLines();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('📏 Road ki lines', style: ts(17, w: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Jaise "Toppers minimum 8h" ya "Kam se kam 3h". Jitni chahe utni lines.', style: ts(12, c: P.muted)),
          const SizedBox(height: 12),
          for (final x in l)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(radius: 8, backgroundColor: Color(((x['color'] ?? 0xFF338CED) as num).toInt())),
              title: Text('${x['label']}', style: ts(14, w: FontWeight.w600)),
              subtitle: Text(fmtH(((x['hours'] ?? 0) as num).toDouble()), style: ts(12, c: P.muted)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: Icon(Icons.edit_outlined, size: 19, color: P.muted), onPressed: () => lineDialog(context, x)),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 19, color: cRed),
                  onPressed: () async {
                    if (await confirm(context, '"${x['label']}" line hata dein?')) store.delete('hourlines', x['id']);
                  },
                ),
              ]),
            ),
          const SizedBox(height: 8),
          Btn('+ Nayi line', expand: true, onTap: () => lineDialog(context, null)),
        ]),
      ),
    );
  }
}

Future<void> lineDialog(BuildContext context, Doc? x) async {
  final label = TextEditingController(text: '${x?['label'] ?? ''}');
  var hours = ((x?['hours'] ?? 6) as num).toDouble();
  var color = ((x?['color'] ?? lineColors[store.all('hourlines').length % lineColors.length]) as num).toInt();
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(x == null ? 'Nayi line' : 'Line edit', style: ts(17, w: FontWeight.w700)),
        content: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Lab('Naam / text'),
            TextField(controller: label, style: ts(14), decoration: const InputDecoration(hintText: 'jaise: Toppers minimum')),
            const SizedBox(height: 12),
            const Lab('Kitne ghante'),
            StepperBox(fmtH(hours), () => setS(() => hours = max(0.5, hours - 0.5)), () => setS(() => hours = min(20, hours + 0.5))),
            const SizedBox(height: 12),
            const Lab('Colour'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final col in lineColors)
                GestureDetector(
                  onTap: () => setS(() => color = col),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(color: Color(col), shape: BoxShape.circle, border: Border.all(color: color == col ? P.text : Colors.transparent, width: 2.5)),
                  ),
                ),
            ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: ts(13, c: P.muted))),
          FilledButton(
            onPressed: () {
              final doc = {'label': label.text.trim().isEmpty ? fmtH(hours) : label.text.trim(), 'hours': hours, 'color': color};
              if (x == null) {
                store.add('hourlines', doc);
              } else {
                store.update('hourlines', x['id'], doc);
              }
              Navigator.pop(c);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

// ---------------- day sheet: hours, text + audio notes ----------------
Future<void> openDay(BuildContext context, DateTime d) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (c) => Padding(padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom), child: DaySheet(d)),
    );

class DaySheet extends StatefulWidget {
  final DateTime day;
  const DaySheet(this.day, {super.key});
  @override
  State<DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<DaySheet> {
  final _text = TextEditingController();
  final _rec = AudioRecorder();
  final _player = AudioPlayer();
  bool recording = false;
  DateTime? recStart;
  Timer? _tick;
  String? playing;
  StreamSubscription? _done;
  String _mime = 'audio/mp4';

  String get key => dkey(widget.day);

  @override
  void initState() {
    super.initState();
    _done = _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => playing = null);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _done?.cancel();
    if (recording) _rec.cancel();
    _rec.dispose();
    _player.dispose();
    _text.dispose();
    super.dispose();
  }

  void _addText() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    store.add('daynotes', {'date': key, 'kind': 'text', 'text': t, 'at': DateTime.now().millisecondsSinceEpoch});
    _text.clear();
  }

  Future<void> _startRec() async {
    try {
      if (!await _rec.hasPermission()) {
        if (mounted) toast(context, 'Mic ki permission do (Settings → Apps → SSSC Tracker → Microphone)');
        return;
      }
      var enc = AudioEncoder.aacLc;
      _mime = 'audio/mp4';
      if (!await _rec.isEncoderSupported(enc)) {
        enc = AudioEncoder.opus;
        _mime = 'audio/webm';
      }
      var path = '';
      if (!kIsWeb) path = '${(await getTemporaryDirectory()).path}/note_${DateTime.now().millisecondsSinceEpoch}.m4a';
      await _rec.start(RecordConfig(encoder: enc, bitRate: 24000, sampleRate: 16000, numChannels: 1), path: path);
      HapticFeedback.mediumImpact();
      setState(() {
        recording = true;
        recStart = DateTime.now();
      });
      _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
        if (!mounted) return;
        setState(() {});
        if (DateTime.now().difference(recStart!).inSeconds >= 180) _stopRec(); // 3 min max
      });
    } catch (e) {
      if (mounted) toast(context, 'Recording shuru nahi hui: $e');
    }
  }

  Future<void> _stopRec({bool save = true}) async {
    _tick?.cancel();
    final dur = DateTime.now().difference(recStart ?? DateTime.now()).inMilliseconds;
    setState(() => recording = false);
    try {
      final path = await _rec.stop();
      if (!save || path == null || dur < 700) return;
      final bytes = await XFile(path).readAsBytes();
      if (!kIsWeb) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      final id = await images.saveBytes(bytes);
      store.add('daynotes', {'date': key, 'kind': 'audio', 'audioId': id, 'durMs': dur, 'mime': _mime, 'at': DateTime.now().millisecondsSinceEpoch});
      HapticFeedback.lightImpact();
    } catch (e) {
      if (mounted) toast(context, 'Audio save nahi hua: $e');
    }
  }

  Future<void> _play(Doc n) async {
    if (playing == n['id']) {
      await _player.stop();
      setState(() => playing = null);
      return;
    }
    final b = await images.load('${n['audioId']}');
    if (b == null) {
      if (mounted) toast(context, 'Audio nahi mila (net on karke dobara try karo)');
      return;
    }
    try {
      await _player.stop();
      await _player.play(BytesSource(b, mimeType: '${n['mime'] ?? 'audio/mp4'}'));
      setState(() => playing = n['id']);
    } catch (e) {
      if (mounted) toast(context, 'Audio chal nahi raha: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final notes = dayNotes(key);
    final m = minutesOn(key);
    final lines = hourLines();
    final c = dayColor(m / 60, lines);
    String? where;
    for (final l in lines) {
      if (m / 60 >= ((l['hours'] ?? 0) as num)) {
        where = '${l['label']} ke upar ✓';
        break;
      }
    }
    if (where == null && lines.isNotEmpty) where = '${lines.last['label']} se neeche';
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .85),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 16, 18, 18), children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(daysBetween(widget.day, today()) == 0 ? 'Aaj · ${fmtDateLong(widget.day)}' : fmtDateLong(widget.day), style: ts(17, w: FontWeight.w800)),
                if (where != null) Text(where, style: ts(12, c: c, w: FontWeight.w600)),
              ]),
            ),
            Text(fmtMin(m), style: ts(22, w: FontWeight.w800, c: c)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Text('Ghante theek karo', style: ts(12.5, c: P.muted)),
            const Spacer(),
            for (final delta in [-30, -15, 15, 30])
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: SmallChip(delta > 0 ? '+${delta}m' : '${delta}m', onTap: () => addMinutes(key, delta)),
              ),
          ]),
          const SizedBox(height: 14),
          const H3('Notes'),
          if (notes.isEmpty) Text('Is din kya hua? Kyun kam padhe, kya galti hui… likho ya bolke record karo.', style: ts(12.5, c: P.muted)),
          for (final n in notes)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              decoration: BoxDecoration(color: P.input, borderRadius: BorderRadius.circular(12), border: Border.all(color: P.border)),
              child: Row(children: [
                if (n['kind'] == 'audio') ...[
                  GestureDetector(
                    onTap: () => _play(n),
                    child: CircleAvatar(
                      radius: 17,
                      backgroundColor: P.accent,
                      child: Icon(playing == n['id'] ? Icons.stop : Icons.play_arrow, color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text('🎤 Voice note · ${fmtDur(((n['durMs'] ?? 0) as num).toInt())}', style: ts(13.5, w: FontWeight.w600))),
                ] else
                  Expanded(child: Text('${n['text']}', style: ts(13.5, h: 1.4))),
                IconButton(
                  icon: Icon(Icons.close, size: 17, color: P.muted),
                  onPressed: () async {
                    if (await confirm(context, 'Ye note delete karein?')) {
                      if (n['kind'] == 'audio') images.delete('${n['audioId']}');
                      store.delete('daynotes', n['id']);
                    }
                  },
                ),
              ]),
            ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _text,
                style: ts(14),
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(hintText: 'Likho: aaj phone pe time gaya…'),
                onSubmitted: (_) => _addText(),
              ),
            ),
            const SizedBox(width: 8),
            Btn('Save', small: true, onTap: _addText),
          ]),
          const SizedBox(height: 12),
          if (recording)
            Btn('⏹  Rokho aur save karo  ·  ${fmtDur(DateTime.now().difference(recStart!).inMilliseconds)}', color: cRed, expand: true, onTap: () => _stopRec())
          else
            Btn('🎤  Bolke record karo', ghost: true, expand: true, onTap: _startRec),
          if (recording)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Center(child: TextButton(onPressed: () => _stopRec(save: false), child: Text('Cancel', style: ts(12.5, c: P.muted)))),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Audio 3 minute tak. Phone aur website dono pe sun sakte ho (login ho to).', style: ts(11, c: P.muted)),
          ),
        ]),
      ),
    );
  }
}
