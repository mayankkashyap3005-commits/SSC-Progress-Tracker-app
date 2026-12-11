import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/pwidgets.dart';
import '../../logic/rules.dart';
import '../../platform/phone.dart';
import '../theme.dart';
import '../shell.dart' show PageBody;
import '../widgets/common.dart';

/// Widgets tab: pretty progress widgets + the todo/targets widget, with settings and "home screen pe lagao".
class WidgetsPage extends StatefulWidget {
  const WidgetsPage({super.key});
  @override
  State<WidgetsPage> createState() => _WidgetsPageState();
}

class _WidgetsPageState extends State<WidgetsPage> {
  List<(int, String?)> placed = [];
  bool todoPlaced = false;

  @override
  void initState() {
    super.initState();
    _refreshPlaced();
  }

  Future<void> _refreshPlaced() async {
    final p = await phone.placedProgressWidgets();
    final t = await phone.hasTodoWidget();
    if (mounted) {
      setState(() {
        placed = p;
        todoPlaced = t;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final list = pwidgets();
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return PageBody([
      PageHeader('🧩 Widgets', subtitle: 'Home screen pe progress dekho, bina app khole', actions: [
        Btn('+ Naya widget', small: true, onTap: () => _edit(context, null)),
      ]),
      if (!isAndroid) const Alert('📱 Home screen widget sirf Android app mein lagta hai. Yahan design bana lo, phone pe apne aap aa jayega.'),
      if (isAndroid && placed.isNotEmpty) _placedCard(list),
      const H3('Progress widgets'),
      if (list.isEmpty) Text('Koi widget nahi. "+ Naya widget" dabao.', style: ts(12.5, c: P.muted)),
      Wrap(spacing: 12, runSpacing: 12, children: [
        for (final d in list)
          SizedBox(
            width: narrow ? (MediaQuery.sizeOf(context).width - 40) / 2 : 230,
            child: GestureDetector(
              onTap: () => _edit(context, d),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                AspectRatio(aspectRatio: 1.25, child: PWPreview(resolvePW(d))),
                const SizedBox(height: 5),
                Text(pwTypeNames[d['type']] ?? '', style: ts(11, c: P.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
      ]),
      Text('Widget pe tap karo = edit. Edit mein "📲 Home screen pe lagao" dabao.', style: ts(11.5, c: P.muted)),
      const SizedBox(height: 4),
      TodoWidgetSettings(placed: todoPlaced, onPinned: _refreshPlaced),
    ]);
  }

  Widget _placedCard(List<Doc> list) => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H3('Home screen pe lage widgets', trailing: GestureDetector(onTap: _refreshPlaced, child: Icon(Icons.refresh, size: 18, color: P.muted))),
          for (var i = 0; i < placed.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Text('Widget ${i + 1}', style: ts(13, w: FontWeight.w600)),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: list.any((d) => d['id'] == placed[i].$2) ? placed[i].$2 : null,
                    hint: Text('Kaun sa dikhe?', style: ts(12.5, c: P.muted)),
                    items: [for (final d in list) DropdownMenuItem(value: '${d['id']}', child: Text('${d['title']}', style: ts(13)))],
                    onChanged: (v) async {
                      if (v == null) return;
                      await phone.assignProgressWidget(placed[i].$1, v);
                      _refreshPlaced();
                    },
                  ),
                ),
              ]),
            ),
        ]),
      );

  Future<void> _edit(BuildContext context, Doc? d) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PWEditor(d)));
    _refreshPlaced();
  }
}

// ---------------- editor ----------------
class PWEditor extends StatefulWidget {
  final Doc? doc;
  const PWEditor(this.doc, {super.key});
  @override
  State<PWEditor> createState() => _PWEditorState();
}

class _PWEditorState extends State<PWEditor> {
  late Doc d;
  late final TextEditingController title;

  @override
  void initState() {
    super.initState();
    d = widget.doc != null
        ? Map<String, dynamic>.from(widget.doc!)
        : {'title': 'SSSC Exam', 'type': 'exam', 'style': 'dots', 'bg': pwBgChoices[0], 'fg': pwFgChoices[0], 'txt': 0xFFFFFFFF, 'alpha': 100, 'startDate': todayKey};
    title = TextEditingController(text: '${d['title'] ?? ''}');
  }

  void set(String k, dynamic v) => setState(() => d[k] = v);

  String? save() {
    d['title'] = title.text.trim().isEmpty ? (pwTypeNames[d['type']] ?? 'Widget').substring(3) : title.text.trim();
    final id = d['id'] as String?;
    final doc = Map<String, dynamic>.from(d)..remove('id');
    if (id == null) {
      doc['order'] = pwidgets().length;
      final nid = store.add('pwidgets', doc);
      d['id'] = nid;
      return nid;
    }
    store.put('pwidgets', id, doc);
    return id;
  }

  Widget _colors(String key, List<int> choices) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in choices)
          GestureDetector(
            onTap: () => set(key, c),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Color(c),
                shape: BoxShape.circle,
                border: Border.all(color: d[key] == c ? P.accent : P.border, width: d[key] == c ? 3 : 1),
              ),
            ),
          ),
      ]);

  Future<void> _pickDate(String key, DateTime init) async {
    final v = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2035));
    if (v != null) set(key, dkey(v));
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final type = '${d['type']}';
    final subs = subjects();
    d['title'] = title.text;
    return BgScaffold(
      title: widget.doc == null ? 'Naya widget' : 'Widget edit',
      actions: [
        if (widget.doc != null)
          IconButton(
            icon: const Icon(Icons.delete_outline, color: cRed),
            onPressed: () async {
              if (await confirm(context, 'Ye widget delete karein?')) {
                store.delete('pwidgets', widget.doc!['id']);
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
      ],
      body: PageBody([
        Center(child: SizedBox(width: 280, child: AspectRatio(aspectRatio: 1.25, child: PWPreview(resolvePW(d))))),
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Lab('Naam'),
            TextField(controller: title, onChanged: (_) => setState(() {}), style: ts(14)),
            const SizedBox(height: 12),
            const Lab('Kya dikhaye'),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in pwTypes)
                ChoiceChip(
                  label: Text(pwTypeNames[t]!, style: ts(12, c: type == t ? Colors.white : P.text)),
                  selected: type == t,
                  selectedColor: P.accent,
                  backgroundColor: P.input,
                  side: BorderSide(color: P.border),
                  showCheckmark: false,
                  onSelected: (_) {
                    set('type', t);
                    if (title.text.isEmpty || pwTypeNames.values.any((n) => n.endsWith(title.text))) {
                      title.text = pwTypeNames[t]!.substring(3);
                    }
                  },
                ),
            ]),
            if (type == 'date') ...[
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Btn('Shuru: ${fmtDateLong(parseDate(d['startDate']) ?? today())}', ghost: true, small: true, onTap: () => _pickDate('startDate', parseDate(d['startDate']) ?? today()))),
                const SizedBox(width: 8),
                Expanded(
                    child: Btn('Tak: ${fmtDateLong(parseDate(d['endDate']) ?? today().add(const Duration(days: 30)))}',
                        ghost: true, small: true, onTap: () => _pickDate('endDate', parseDate(d['endDate']) ?? today().add(const Duration(days: 30))))),
              ]),
            ],
            if (type == 'exam') ...[
              const SizedBox(height: 12),
              Text('Exam date Settings se aati hai (${fmtDateLong(examDate())}).', style: ts(11.5, c: P.muted)),
              const SizedBox(height: 6),
              Btn('Countdown shuru: ${fmtDateLong(parseDate(d['startDate']) ?? today())}', ghost: true, small: true,
                  onTap: () => _pickDate('startDate', parseDate(d['startDate']) ?? today())),
            ],
            if (type == 'subject') ...[
              const SizedBox(height: 12),
              DropdownButton<String>(
                isExpanded: true,
                value: subs.any((s) => s['id'] == d['subjectId']) ? d['subjectId'] : null,
                hint: Text('Subject chuno', style: ts(13, c: P.muted)),
                items: [for (final s in subs) DropdownMenuItem(value: '${s['id']}', child: Text('${s['name']}', style: ts(13)))],
                onChanged: (v) {
                  set('subjectId', v);
                  title.text = '${subs.firstWhere((s) => s['id'] == v)['name']}';
                },
              ),
            ],
            const SizedBox(height: 14),
            const Lab('Style'),
            Seg(pwStyleNames, max(0, pwStyles.indexOf('${d['style']}')), (i) => set('style', pwStyles[i])),
            const SizedBox(height: 14),
            const Lab('Background'),
            _colors('bg', pwBgChoices),
            const SizedBox(height: 12),
            const Lab('Dots / bars ka colour'),
            _colors('fg', pwFgChoices),
            const SizedBox(height: 12),
            const Lab('Text colour'),
            Seg(const ['Safed', 'Kaala'], d['txt'] == 0xFF111111 ? 1 : 0, (i) => set('txt', i == 0 ? 0xFFFFFFFF : 0xFF111111)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('Opacity', style: ts(13))),
              Text('${((d['alpha'] ?? 100) as num).round()}%', style: ts(13, w: FontWeight.w700)),
            ]),
            Slider(value: ((d['alpha'] ?? 100) as num).toDouble().clamp(0, 100), min: 0, max: 100, divisions: 20, onChanged: (v) => set('alpha', v.round())),
          ]),
        ),
        Btn('💾 Save karo', expand: true, onTap: () {
          save();
          Navigator.pop(context);
        }),
        if (isAndroid)
          Btn('📲 Save + Home screen pe lagao', ghost: true, expand: true, onTap: () async {
            final id = save();
            final ok = await phone.pinProgressWidget(id!);
            if (!context.mounted) return;
            toast(context, ok ? 'Phone pucchega "Add widget?" → Add dabao' : 'Aapka launcher seedha add nahi karta. Home screen pe lamba dabao → Widgets → SSSC Progress');
          }),
        if (isAndroid)
          Text('Ya fir: home screen pe khali jagah lamba dabao → Widgets → SSSC Tracker → "SSSC Progress". Phir yahan Widgets tab mein chuno kaun sa dikhe.',
              style: ts(11.5, c: P.muted)),
      ]),
    );
  }
}

// ---------------- preview (same drawing as the phone widget) ----------------
class PWPreview extends StatelessWidget {
  final PwData data;
  const PWPreview(this.data, {super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PWPainter(data), child: const SizedBox.expand());
}

class _PWPainter extends CustomPainter {
  final PwData d;
  _PWPainter(this.d);

  @override
  void paint(Canvas cv, Size size) {
    final w = size.width, h = size.height;
    final s = w / 250;
    final bgPaint = Paint()..color = Color(d.bg | 0xFF000000).withAlpha(d.alpha);
    cv.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(22 * s)), bgPaint);
    final pad = 14 * s;
    final titleSize = min(18 * s, w / 11);
    final txt = Color(d.txt | 0xFF000000);
    void text(String t, double x, double y, double fs, Color c, {bool bold = false}) {
      final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontSize: fs, color: c, fontWeight: bold ? FontWeight.w700 : FontWeight.w400, fontFamily: 'Inter')),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: max(1, w - 2 * pad));
      tp.paint(cv, Offset(x, y - tp.height * .8));
    }

    text(d.title, pad, pad + titleSize, titleSize, txt, bold: true);
    final sub = d.style == 'ring' && d.end == null ? '${(d.pct * 100).round()}%  ${d.label}'.trim() : d.label;
    text(sub, pad, pad + titleSize * 2.1, titleSize * .82, txt.withAlpha(150));

    final top = pad + titleSize * 2.6;
    final a = Rect.fromLTRB(pad, top, w - pad, h - pad);
    if (a.height <= 8 || a.width <= 8) return;
    final fg = Color(d.fg | 0xFF000000);
    switch (d.style) {
      case 'ring':
        _ring(cv, a, fg, txt);
      case 'bars':
        _bars(cv, a, fg, s);
      case 'squares':
        _grid(cv, a, fg, true);
      default:
        _grid(cv, a, fg, false);
    }
  }

  (int, int) _units(int filled, int total, int cap) {
    if (total <= cap) return (filled, total);
    final per = (total / cap).ceil();
    return (filled ~/ per, (total / per).ceil());
  }

  void _grid(Canvas cv, Rect a, Color fg, bool square) {
    final (filled, n) = _units(d.filled, d.total, 160);
    final ratio = a.width / a.height;
    var cols = max(1, sqrt(n * ratio).ceil());
    var rows = (n / cols).ceil();
    while (rows > 1 && (cols - 1) * rows >= n) {
      cols--;
    }
    rows = (n / cols).ceil();
    final cell = min(a.width / cols, a.height / rows);
    final gap = cell * .22;
    final sz = cell - gap;
    final ox = a.left + (a.width - cols * cell) / 2 + gap / 2;
    final oy = a.top + (a.height - rows * cell) / 2 + gap / 2;
    for (var i = 0; i < n; i++) {
      final x = ox + (i % cols) * cell, y = oy + (i ~/ cols) * cell;
      final done = i < filled;
      if (square) {
        final p = Paint()..color = done ? fg : fg.withAlpha(200);
        if (done) {
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, sz, sz), Radius.circular(sz * .22)), p);
        } else {
          final sw = max(1.0, sz * .09);
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw;
          cv.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x + sw / 2, y + sw / 2, sz - sw, sz - sw), Radius.circular(sz * .22)), p);
        }
      } else {
        cv.drawCircle(Offset(x + sz / 2, y + sz / 2), sz / 2, Paint()..color = done ? fg : fg.withAlpha(70));
      }
    }
  }

  void _bars(Canvas cv, Rect a, Color fg, double s) {
    final (filled, n) = _units(d.filled, d.total, 24);
    final bw = a.width / n;
    final gap = bw * .28;
    for (var i = 0; i < n; i++) {
      final x = a.left + i * bw + gap / 2;
      final r = Rect.fromLTRB(x, a.top, x + bw - gap, a.bottom);
      final rr = Radius.circular((bw - gap) / 2);
      if (i < filled) {
        cv.drawRRect(RRect.fromRectAndRadius(r, rr), Paint()..color = fg);
      } else {
        cv.drawRRect(RRect.fromRectAndRadius(r.deflate(1), rr),
            Paint()
              ..color = fg.withAlpha(170)
              ..style = PaintingStyle.stroke
              ..strokeWidth = max(1.2, 1.4 * s));
      }
    }
  }

  void _ring(Canvas cv, Rect a, Color fg, Color txt) {
    final dd = min(a.width, a.height);
    final stroke = dd * .16;
    final c = Offset(a.right - dd / 2, a.center.dy);
    final r = Rect.fromCircle(center: c, radius: dd / 2 - stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = fg.withAlpha(60);
    cv.drawArc(r, 0, 2 * pi, false, p);
    p.color = fg;
    if (d.pct > 0) cv.drawArc(r, -pi / 2, 2 * pi * d.pct, false, p);
    final tp = TextPainter(
      text: TextSpan(text: '${(d.pct * 100).round()}%', style: TextStyle(fontSize: dd * .22, color: txt, fontWeight: FontWeight.w700, fontFamily: 'Inter')),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(cv, Offset(a.left, a.bottom - dd * .05 - tp.height * .8));
  }

  @override
  bool shouldRepaint(covariant _PWPainter o) => true;
}

// ---------------- todo / targets widget ----------------
class TodoWidgetSettings extends StatelessWidget {
  final bool placed;
  final VoidCallback? onPinned;
  const TodoWidgetSettings({super.key, this.placed = false, this.onPinned});

  @override
  Widget build(BuildContext context) {
    watch(context);
    final op = store.s<num>('widgetOpacity', 90).toDouble();
    final bg = store.s<num>('widgetBg', 0xFF17171D).toInt();
    final size = store.s<String>('widgetTextSize', 'normal');
    const bgs = [0xFF17171D, 0xFF000000, 0xFFFFFFFF, 0xFF0E1C33, 0xFF3B1A6E, 0xFF13281E, 0xFFE8618C, 0xFF338CED];
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('📝 Notes / Todo widget', trailing: placed ? const Pill('Home screen pe hai ✓', cGreen) : null),
        _TodoPreview(),
        const SizedBox(height: 14),
        const Lab('Kya dikhe'),
        Seg(const ['Streak', 'Targets', 'Dono'], ['streak', 'targets', 'both'].indexOf(store.s<String>('widgetStyle', 'both')),
            (i) => store.setSetting('widgetStyle', ['streak', 'targets', 'both'][i])),
        const SizedBox(height: 12),
        const Lab('Background colour'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in bgs)
            GestureDetector(
              onTap: () => store.setSetting('widgetBg', c),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: bg == c ? P.accent : P.border, width: bg == c ? 3 : 1)),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        Row(children: [Expanded(child: Text('Opacity (kitna dikhe)', style: ts(13))), Text('${op.round()}%', style: ts(13, w: FontWeight.w700))]),
        Slider(value: op.clamp(0, 100), min: 0, max: 100, divisions: 20, onChanged: (v) => store.setSetting('widgetOpacity', v.round())),
        const Lab('Text size'),
        Seg(const ['Chhota', 'Normal', 'Bada'], ['small', 'normal', 'large'].indexOf(size), (i) => store.setSetting('widgetTextSize', ['small', 'normal', 'large'][i])),
        const SizedBox(height: 10),
        Text('Widget pe: target tap = tick (line lag jayegi + vibration + Shabash), list scroll hoti hai, ＋ = naya target, streak tap = aaj count.',
            style: ts(11.5, c: P.muted)),
        if (isAndroid) ...[
          const SizedBox(height: 12),
          Btn('📲 Home screen pe lagao', expand: true, ghost: placed, onTap: () async {
            final ok = await phone.pinTodoWidget();
            onPinned?.call();
            if (!context.mounted) return;
            toast(context, ok ? 'Phone pucchega "Add widget?" → Add dabao' : 'Home screen pe lamba dabao → Widgets → SSSC Tracker');
          }),
        ],
      ]),
    );
  }
}

class _TodoPreview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final bg = Color(store.s<num>('widgetBg', 0xFF17171D).toInt());
    final op = store.s<num>('widgetOpacity', 90).toDouble();
    final lum = 0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b;
    final dark = lum > .6 && op > 40;
    final main = dark ? const Color(0xFF1A1A1A) : const Color(0xFFEFEFEF);
    final muted = dark ? const Color(0xFF666666) : const Color(0xFF8C8C8C);
    final sc = {'small': .85, 'large': 1.2}[store.s<String>('widgetTextSize', 'normal')] ?? 1.0;
    final style = store.s<String>('widgetStyle', 'both');
    final l = targetsOn(todayKey);
    final dn = l.where((t) => t['done'] == true).length;
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: op / 100),
        borderRadius: BorderRadius.circular(20),
        image: null,
        border: Border.all(color: P.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (style != 'targets')
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('🔥 ${streak()} din streak${checkedInToday() ? ' ✓' : ' · tap karo'}', style: ts(17 * sc, w: FontWeight.w700, c: main)),
                Text('Aaj ${fmtMin(minutesOn(todayKey))} / ${fmtHours(dailyTarget)}', style: ts(12 * sc, c: muted)),
              ]),
            ),
            Text('⏳ ${daysLeft()} din', style: ts(12, w: FontWeight.w700, c: cAmber)),
          ]),
        if (style != 'streak') ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text("Today's targets  $dn/${l.length}", style: ts(12 * sc, w: FontWeight.w700, c: const Color(0xFF338CED)))),
            Text('＋', style: ts(20, w: FontWeight.w700, c: const Color(0xFF338CED))),
          ]),
          if (l.isEmpty) Text('Koi target nahi. ＋ dabao aur add karo.', style: ts(13, c: muted)),
          for (final t in l.take(5))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('${t['done'] == true ? '✅' : '⬜'}  ${t['title']}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ts(14 * sc, c: t['done'] == true ? muted : main, deco: t['done'] == true ? TextDecoration.lineThrough : null)),
            ),
          if (l.length > 5) Text('… +${l.length - 5} aur (scroll)', style: ts(11.5, c: muted)),
        ],
      ]),
    );
  }
}

/// Opens the "add target" box (used when the widget's ＋ is tapped).
Future<void> quickAddTarget(BuildContext context) async {
  final v = await askText(context, 'Aaj ka target', hint: 'jaise: Polity ch 3 padhna');
  if (v != null && v.trim().isNotEmpty) {
    addTarget(todayKey, v.trim());
    if (context.mounted) toast(context, '✅ Target add ho gaya, widget pe bhi dikhega');
  }
}
