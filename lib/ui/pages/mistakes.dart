import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/images.dart';
import '../../data/store.dart';
import '../../logic/rules.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';

const mistakeTypes = ['Concept', 'Silly', 'Time', 'Guess'];

/// A highlight stroke on a photo. Points are 0..1 of the photo's width/height.
List<List<Offset>> _pts(dynamic marks) => [
      for (final m in (marks is List ? marks : const []))
        if (m is Map && m['p'] is List)
          [for (var i = 0; i + 1 < (m['p'] as List).length; i += 2) Offset(((m['p'] as List)[i] as num).toDouble(), ((m['p'] as List)[i + 1] as num).toDouble())]
    ];

class MarksPainter extends CustomPainter {
  final List marks;
  MarksPainter(this.marks);
  @override
  void paint(Canvas canvas, Size size) {
    final pts = _pts(marks);
    for (var k = 0; k < pts.length; k++) {
      final m = marks[k] as Map;
      final marker = m['k'] != 'pen';
      final paint = Paint()
        ..color = Color(((m['c'] ?? 0xFFFFEB3B) as num).toInt()).withValues(alpha: marker ? .42 : .95)
        ..strokeWidth = (marker ? .035 : .008) * size.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final l = pts[k];
      if (l.isEmpty) continue;
      final path = Path()..moveTo(l.first.dx * size.width, l.first.dy * size.height);
      for (final o in l.skip(1)) {
        path.lineTo(o.dx * size.width, o.dy * size.height);
      }
      if (l.length == 1) path.lineTo(l.first.dx * size.width + .5, l.first.dy * size.height);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

Future<(Uint8List, double)?> _loadWithRatio(String id) async {
  final b = await images.load(id);
  if (b == null) return null;
  final codec = await ui.instantiateImageCodec(b);
  final f = await codec.getNextFrame();
  return (b, f.image.width / f.image.height);
}

/// Shows a saved question photo with its highlights. Tap to see it full screen.
class QImage extends StatelessWidget {
  final String id;
  final double? height;
  final List? marks;
  const QImage(this.id, {super.key, this.height, this.marks});

  static Widget framed(Uint8List b, double ratio, List? marks) => AspectRatio(
        aspectRatio: ratio,
        child: Stack(fit: StackFit.expand, children: [
          Image.memory(b, fit: BoxFit.fill),
          if (marks != null && marks.isNotEmpty) CustomPaint(painter: MarksPainter(marks)),
        ]),
      );

  @override
  Widget build(BuildContext context) => FutureBuilder<(Uint8List, double)?>(
        future: _loadWithRatio(id),
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return SizedBox(height: height ?? 160, child: const Center(child: CircularProgressIndicator(strokeWidth: 2)));
          }
          final d = s.data;
          if (d == null) {
            return Container(
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: P.input, borderRadius: BorderRadius.circular(10)),
              child: Text('Photo nahi mili (login karke dekho)', style: ts(11.5, c: P.muted)),
            );
          }
          return GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => Scaffold(
                      backgroundColor: Colors.black,
                      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                      body: InteractiveViewer(maxScale: 5, child: Center(child: framed(d.$1, d.$2, marks))),
                    ))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height ?? 260),
                child: Center(child: framed(d.$1, d.$2, marks)),
              ),
            ),
          );
        },
      );
}

/// Draw on the photo to mark where the mistake was.
class HighlightEditor extends StatefulWidget {
  final String imageId;
  final List initial;
  const HighlightEditor(this.imageId, this.initial, {super.key});
  @override
  State<HighlightEditor> createState() => _HighlightEditorState();
}

class _HighlightEditorState extends State<HighlightEditor> {
  late List<Map<String, dynamic>> marks = [for (final m in widget.initial) Map<String, dynamic>.from(m as Map)];
  int color = 0xFFFFEB3B;
  String kind = 'marker';

  void _add(Offset local, Size size, {bool start = false}) {
    final x = (local.dx / size.width).clamp(0.0, 1.0), y = (local.dy / size.height).clamp(0.0, 1.0);
    setState(() {
      if (start) marks.add({'c': color, 'k': kind, 'p': <double>[]});
      (marks.last['p'] as List).addAll([double.parse(x.toStringAsFixed(3)), double.parse(y.toStringAsFixed(3))]);
    });
  }

  @override
  Widget build(BuildContext context) {
    const colors = [0xFFFFEB3B, 0xFFFF5252, 0xFF4CAF50, 0xFF40C4FF];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Galti highlight karo'),
        actions: [
          IconButton(icon: const Icon(Icons.undo), onPressed: marks.isEmpty ? null : () => setState(() => marks.removeLast())),
          TextButton(onPressed: () => Navigator.pop(context, marks), child: const Text('Done', style: TextStyle(color: Colors.white, fontSize: 16))),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: FutureBuilder<(Uint8List, double)?>(
            future: _loadWithRatio(widget.imageId),
            builder: (c, s) {
              final d = s.data;
              if (d == null) return const Center(child: CircularProgressIndicator());
              return Center(
                child: AspectRatio(
                  aspectRatio: d.$2,
                  child: LayoutBuilder(builder: (c, box) {
                    final size = Size(box.maxWidth, box.maxHeight);
                    return GestureDetector(
                      onPanStart: (e) => _add(e.localPosition, size, start: true),
                      onPanUpdate: (e) => _add(e.localPosition, size),
                      child: Stack(fit: StackFit.expand, children: [
                        Image.memory(d.$1, fit: BoxFit.fill),
                        CustomPaint(painter: MarksPainter(marks)),
                      ]),
                    );
                  }),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              for (final k in ['marker', 'pen'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(k == 'marker' ? '🖍️ Marker' : '✏️ Pen'), selected: kind == k, onSelected: (_) => setState(() => kind = k)),
                ),
              const Spacer(),
              for (final c in colors)
                GestureDetector(
                  onTap: () => setState(() => color = c),
                  child: Container(
                    width: 30,
                    height: 30,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: color == c ? 3 : 0)),
                  ),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Text with *starred* parts shown highlighted.
Widget hiText(String text, TextStyle style) {
  final spans = <TextSpan>[];
  final parts = text.split('*');
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    spans.add(TextSpan(
        text: parts[i],
        style: i.isOdd ? style.copyWith(backgroundColor: const Color(0x99FFEB3B), color: P.light ? Colors.black : Colors.white, fontWeight: FontWeight.w700) : style));
  }
  return Text.rich(TextSpan(children: spans));
}

Future<void> mistakeDialog(BuildContext context, {Doc? m, String? chapterId, String? subjectId, String? mockId, String? section}) async {
  final q = TextEditingController(text: m?['question'] ?? '');
  final right = TextEditingController(text: m?['right'] ?? '');
  final why = TextEditingController(text: m?['why'] ?? '');
  var type = (m?['type'] ?? 'Concept') as String;
  var subj = (m?['subjectId'] ?? subjectId) as String?;
  var chap = (m?['chapterId'] ?? chapterId) as String?;
  var imageId = m?['imageId'] as String?;
  var marks = List.of((m?['marks'] as List?) ?? const []);
  var busy = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final subs = subjects();
        final chs = subj == null ? <Doc>[] : chaptersOf(subj!);
        Future<void> pick(bool camera) async {
          set(() => busy = true);
          try {
            final id = await images.pick(camera: camera);
            if (id != null) set(() => imageId = id);
          } catch (e) {
            if (c.mounted) toast(c, 'Photo nahi li ja saki: $e');
          }
          set(() => busy = false);
        }

        return AlertDialog(
          title: Text(m == null ? 'Galat question save karo' : 'Edit', style: ts(16, w: FontWeight.w700)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Lab('Question ki photo (optional)'),
                if (imageId != null) ...[
                  QImage(imageId!, height: 180, marks: marks, key: ValueKey(marks.length)),
                  Row(children: [
                    Expanded(
                      child: Btn('🖍️ Galti highlight karo', small: true, onTap: () async {
                        final r = await Navigator.of(c).push<List>(MaterialPageRoute(builder: (_) => HighlightEditor(imageId!, marks)));
                        if (r != null) set(() => marks = r);
                      }),
                    ),
                    TextButton(
                        onPressed: () => set(() {
                              imageId = null;
                              marks = [];
                            }),
                        child: const Text('Photo hatao', style: TextStyle(color: cRed))),
                  ]),
                ] else
                  Row(children: [
                    Expanded(child: Btn(busy ? 'Ruko…' : '📷 Camera', ghost: true, expand: true, onTap: busy ? null : () => pick(true))),
                    const SizedBox(width: 8),
                    Expanded(child: Btn(busy ? 'Ruko…' : '🖼️ Gallery', ghost: true, expand: true, onTap: busy ? null : () => pick(false))),
                  ]),
                const SizedBox(height: 10),
                TextField(controller: q, maxLines: 3, decoration: const InputDecoration(hintText: 'Question (text). Galat hissa *star* ke beech likho to highlight hoga')),
                const SizedBox(height: 8),
                TextField(controller: why, maxLines: 2, decoration: const InputDecoration(hintText: 'Maine kya galti ki thi? (*star* = highlight)')),
                const SizedBox(height: 8),
                TextField(controller: right, maxLines: 2, decoration: const InputDecoration(hintText: 'Sahi answer / sahi tarika')),
                const SizedBox(height: 10),
                const Lab('Galti ka type'),
                Seg(mistakeTypes, mistakeTypes.indexOf(type), (i) => set(() => type = mistakeTypes[i])),
                if (chapterId == null) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String?>(
                    initialValue: subj,
                    decoration: const InputDecoration(hintText: 'Subject'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('— Subject —')),
                      for (final s in subs) DropdownMenuItem(value: s['id'] as String, child: Text('${s['name']}')),
                    ],
                    onChanged: (v) => set(() {
                      subj = v;
                      chap = null;
                    }),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    key: ValueKey(subj),
                    initialValue: chs.any((x) => x['id'] == chap) ? chap : null,
                    decoration: const InputDecoration(hintText: 'Chapter'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('— Chapter —')),
                      for (final x in chs) DropdownMenuItem(value: x['id'] as String, child: Text('${x['name']}', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => set(() => chap = v),
                  ),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
          ],
        );
      },
    ),
  );
  if (ok != true) return;
  if (q.text.trim().isEmpty && imageId == null) {
    if (context.mounted) toast(context, 'Question ya photo me se kuch to daalo');
    return;
  }
  if (m != null && m['imageId'] != null && m['imageId'] != imageId) images.delete(m['imageId']);
  final doc = {
    'question': q.text.trim(),
    'imageId': imageId,
    'marks': imageId == null ? [] : marks,
    'right': right.text.trim(),
    'why': why.text.trim(),
    'type': type,
    'subjectId': subj,
    'chapterId': chap,
    if (mockId != null) 'mockId': mockId,
    if (section != null) 'section': section,
    'source': mockId != null ? 'mock' : (m?['source'] ?? 'practice'),
  };
  if (m == null) {
    store.add('mistakes', {...doc, 'date': todayKey, 'fixed': false, 'retries': 0});
  } else {
    store.update('mistakes', m['id'], doc);
  }
}

Future<void> deleteMistake(BuildContext context, Doc m) async {
  if (!await confirm(context, 'Ye galti delete karni hai?')) return;
  if (m['imageId'] is String) images.delete(m['imageId']);
  store.delete('mistakes', m['id']);
}

class MistakeCard extends StatelessWidget {
  final Doc m;
  const MistakeCard(this.m, {super.key});
  @override
  Widget build(BuildContext context) {
    final ch = store.get('chapters', m['chapterId'] ?? '');
    final sub = store.get('subjects', m['subjectId'] ?? '');
    final fixed = m['fixed'] == true;
    return SCard(
      borderColor: fixed ? cGreen.withValues(alpha: .4) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Pill('${m['type'] ?? 'Concept'}', m['type'] == 'Silly' ? cAmber : (m['type'] == 'Time' ? cViolet : cRed)),
          if (sub != null) Pill('${sub['name']}', P.accent),
          if (ch != null) Text('${ch['name']}', style: ts(11, c: P.muted)),
          if (m['source'] == 'mock') const Pill('Mock', cPink),
          if (fixed) const Pill('✓ Fixed', cGreen),
          Text('${m['date'] ?? ''}', style: ts(10.5, c: P.muted)),
        ]),
        const SizedBox(height: 9),
        if (m['imageId'] is String) Padding(padding: const EdgeInsets.only(bottom: 8), child: QImage(m['imageId'], height: 200, marks: m['marks'] as List?)),
        if ('${m['question'] ?? ''}'.isNotEmpty) hiText('${m['question']}', ts(14, w: FontWeight.w600, h: 1.4)),
        const SizedBox(height: 6),
        if ('${m['mine'] ?? ''}'.isNotEmpty) Text('❌ Mera: ${m['mine']}', style: ts(12.5, c: cRed)),
        if ('${m['why'] ?? ''}'.isNotEmpty)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: const Color(0x33FFEB3B), borderRadius: BorderRadius.circular(8), border: const Border(left: BorderSide(color: Color(0xFFFFC107), width: 3))),
            child: hiText('⚠️ Galti: ${m['why']}', ts(12.5, h: 1.4)),
          ),
        if ('${m['right'] ?? ''}'.isNotEmpty) Text('✅ Sahi: ${m['right']}', style: ts(12.5, c: cGreen, h: 1.4)),
        Row(children: [
          Text('Practice: ${m['retries'] ?? 0} baar', style: ts(11, c: P.muted)),
          const Spacer(),
          IconButton(
              tooltip: fixed ? 'Fixed hata do' : 'Fixed mark karo',
              icon: Icon(fixed ? Icons.check_circle : Icons.check_circle_outline, size: 19, color: fixed ? cGreen : P.muted),
              onPressed: () => store.update('mistakes', m['id'], {'fixed': !fixed})),
          IconButton(icon: Icon(Icons.edit_outlined, size: 18, color: P.muted), onPressed: () => mistakeDialog(context, m: m)),
          IconButton(icon: Icon(Icons.delete_outline, size: 18, color: P.muted), onPressed: () => deleteMistake(context, m)),
        ]),
      ]),
    );
  }
}

void openPractice(BuildContext context, List<Doc> list) {
  if (list.isEmpty) {
    toast(context, 'Practice ke liye koi question nahi');
    return;
  }
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => PracticePage([for (final m in list) m['id'] as String])));
}

/// One question at a time: think, reveal, mark right/wrong, next.
class PracticePage extends StatefulWidget {
  final List<String> ids;
  const PracticePage(this.ids, {super.key});
  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  int i = 0, right = 0, wrong = 0;
  bool show = false;

  void _mark(bool ok) {
    final m = store.get('mistakes', widget.ids[i]);
    if (m != null) {
      final rc = ok ? ((m['rightCount'] ?? 0) as num).toInt() + 1 : 0;
      store.update('mistakes', widget.ids[i], {'retries': ((m['retries'] ?? 0) as num).toInt() + 1, 'rightCount': rc, 'fixed': rc >= 2});
    }
    setState(() {
      ok ? right++ : wrong++;
      i++;
      show = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final n = widget.ids.length;
    if (i >= n) {
      return BgScaffold(
        title: 'Practice',
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('🎉', style: TextStyle(fontSize: 54)),
              const SizedBox(height: 10),
              Text('Practice khatam!', style: ts(22, w: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('$right sahi · $wrong galat (kul $n)', style: ts(14, c: P.muted)),
              const SizedBox(height: 6),
              Text('2 baar lagatar sahi karne pe question "Fixed" ho jata hai.', style: ts(12, c: P.muted), textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Btn('Dobara karo', onTap: () => setState(() {
                    i = 0;
                    right = 0;
                    wrong = 0;
                  })),
              const SizedBox(height: 10),
              Btn('Wapas jao', ghost: true, onTap: () => Navigator.pop(context)),
            ]),
          ),
        ),
      );
    }
    final raw = store.get('mistakes', widget.ids[i]);
    final m = raw == null ? <String, dynamic>{} : {...raw, 'id': widget.ids[i]};
    final ch = store.get('chapters', m['chapterId'] ?? '');
    return BgScaffold(
      title: 'Practice  ${i + 1}/$n',
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 30), children: [
        ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: i / n, minHeight: 6, color: cViolet, backgroundColor: P.border)),
        const SizedBox(height: 14),
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, children: [
              Pill('${m['type'] ?? 'Concept'}', cRed),
              if (ch != null) Text('${ch['name']}', style: ts(11.5, c: P.muted)),
            ]),
            const SizedBox(height: 10),
            if (m['imageId'] is String) Padding(padding: const EdgeInsets.only(bottom: 10), child: QImage(m['imageId'], height: 340, marks: m['marks'] as List?)),
            if ('${m['question'] ?? ''}'.isNotEmpty) hiText('${m['question']}', ts(16, w: FontWeight.w600, h: 1.45)),
          ]),
        ),
        const SizedBox(height: 14),
        if (!show)
          Btn('🤔 Socho, phir answer dekho', expand: true, onTap: () => setState(() => show = true))
        else ...[
          SCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if ('${m['why'] ?? ''}'.isNotEmpty) Text('⚠️ Pichli baar galti: ${m['why']}', style: ts(13.5, c: cAmber, h: 1.45)),
              if ('${m['right'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('✅ Sahi: ${m['right']}', style: ts(13.5, c: cGreen, h: 1.45))),
              if ('${m['why'] ?? ''}${m['right'] ?? ''}'.isEmpty) Text('Is question ka answer save nahi hai.', style: ts(13, c: P.muted)),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: Btn('✗ Phir galat', color: cRed, expand: true, onTap: () => _mark(false))),
            const SizedBox(width: 10),
            Expanded(child: Btn('✓ Sahi kiya', color: cGreen, expand: true, onTap: () => _mark(true))),
          ]),
        ],
        const SizedBox(height: 10),
        TextButton(onPressed: () => setState(() {
              i++;
              show = false;
            }), child: Text('Skip →', style: ts(13, c: P.muted))),
      ]),
    );
  }
}

int _openCount(bool Function(Doc) f) => store.all('mistakes', (m) => m['fixed'] != true && f(m)).length;

/// Mistake Notebook: subjects → chapters → galtiyan.
class MistakesPage extends StatelessWidget {
  const MistakesPage({super.key});

  @override
  Widget build(BuildContext context) {
    watch(context);
    final subs = subjects();
    final all = store.all('mistakes');
    final open = all.where((m) => m['fixed'] != true).toList();
    return PageBody([
      PageHeader('📕 Mistake Notebook', subtitle: '${open.length} khuli galtiyan · ${all.length - open.length} fixed', actions: [
        Btn('▶ Sab ki practice', color: cViolet, onTap: open.isEmpty ? null : () => openPractice(context, open)),
      ]),
      if (subs.isEmpty) Btn('Pehle subjects add karo', ghost: true, onTap: () => Shell.of(context)?.go(1)),
      LayoutBuilder(builder: (c, box) {
        final cols = box.maxWidth > 900 ? 4 : 2;
        final w = (box.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (var i = 0; i < subs.length; i++)
            SizedBox(
              width: w,
              child: SCard(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SubjectMistakesPage(subs[i]['id']))),
                borderColor: subjectColor(i).withValues(alpha: .5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${subs[i]['emoji'] ?? '📘'}', style: const TextStyle(fontSize: 30)),
                  const SizedBox(height: 8),
                  Text('${subs[i]['name']}', style: ts(15, w: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text('${_openCount((m) => m['subjectId'] == subs[i]['id'])} galtiyan', style: ts(12, c: P.muted)),
                ]),
              ),
            ),
        ]);
      }),
      if (all.any((m) => m['subjectId'] == null || store.get('subjects', m['subjectId']) == null))
        SCard(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChapterMistakesPage(null, null))),
          child: Text('📎 Bina subject wali galtiyan (${all.where((m) => m['subjectId'] == null || store.get('subjects', m['subjectId']) == null).length})', style: ts(13.5)),
        ),
    ]);
  }
}

class SubjectMistakesPage extends StatelessWidget {
  final String subjectId;
  const SubjectMistakesPage(this.subjectId, {super.key});
  @override
  Widget build(BuildContext context) {
    watch(context);
    final s = store.get('subjects', subjectId);
    final chs = chaptersOf(subjectId);
    final open = store.all('mistakes', (m) => m['subjectId'] == subjectId && m['fixed'] != true);
    return BgScaffold(
      title: '${s?['emoji'] ?? ''} ${s?['name'] ?? ''}',
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 30), children: [
        if (open.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 12), child: Btn('▶ ${s?['name']} ki practice (${open.length})', color: cViolet, expand: true, onTap: () => openPractice(context, open))),
        if (chs.isEmpty) Text('Is subject mein koi chapter nahi. Subjects page pe chapter add karo.', style: ts(13, c: P.muted)),
        for (final ch in chs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SCard(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChapterMistakesPage(subjectId, ch['id']))),
              child: Row(children: [
                Expanded(child: Text('${ch['name']}', style: ts(14, w: FontWeight.w600))),
                Builder(builder: (_) {
                  final n = _openCount((m) => m['chapterId'] == ch['id']);
                  return n == 0 ? Text('0', style: ts(12, c: P.muted)) : Pill('$n', cRed, size: 12);
                }),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right, color: P.muted),
              ]),
            ),
          ),
        if (store.all('mistakes', (m) => m['subjectId'] == subjectId && m['chapterId'] == null).isNotEmpty)
          SCard(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChapterMistakesPage(subjectId, null))),
            child: Text('📎 Bina chapter wali galtiyan', style: ts(13.5)),
          ),
      ]),
    );
  }
}

/// One chapter's mistakes: add photo/text, highlight, practice.
class ChapterMistakesPage extends StatefulWidget {
  final String? subjectId, chapterId;
  const ChapterMistakesPage(this.subjectId, this.chapterId, {super.key});
  @override
  State<ChapterMistakesPage> createState() => _ChapterMistakesPageState();
}

class _ChapterMistakesPageState extends State<ChapterMistakesPage> {
  bool showFixed = false;
  @override
  Widget build(BuildContext context) {
    watch(context);
    final ch = widget.chapterId == null ? null : store.get('chapters', widget.chapterId!);
    final all = store.all('mistakes', (m) {
      if (widget.chapterId != null) return m['chapterId'] == widget.chapterId;
      if (widget.subjectId != null) return m['subjectId'] == widget.subjectId && m['chapterId'] == null;
      return m['subjectId'] == null || store.get('subjects', m['subjectId']) == null;
    })
      ..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
    final l = all.where((m) => showFixed || m['fixed'] != true).toList();
    final open = all.where((m) => m['fixed'] != true).toList();
    return BgScaffold(
      title: ch == null ? 'Galtiyan' : '${ch['name']}',
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 30), children: [
        Row(children: [
          Expanded(child: Btn('📷 + Galat question', expand: true, onTap: () => mistakeDialog(context, chapterId: widget.chapterId, subjectId: widget.subjectId))),
          if (open.isNotEmpty) ...[
            const SizedBox(width: 8),
            Btn('▶ Practice (${open.length})', color: cViolet, onTap: () => openPractice(context, open)),
          ],
        ]),
        const SizedBox(height: 10),
        if (all.length != open.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
                onPressed: () => setState(() => showFixed = !showFixed),
                child: Text(showFixed ? 'Fixed wali chhupao' : 'Fixed wali bhi dikhao (${all.length - open.length})', style: ts(12.5, c: P.accent))),
          ),
        if (l.isEmpty) Text('Yahan galat questions ka screenshot ya text save karo, aur galti wala hissa highlight karo.', style: ts(13, c: P.muted)),
        for (final m in l) Padding(padding: const EdgeInsets.only(bottom: 10), child: MistakeCard(m, key: ValueKey(m['id']))),
      ]),
    );
  }
}
