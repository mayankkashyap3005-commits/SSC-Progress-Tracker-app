import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../data/images.dart';
import '../../data/store.dart';
import '../../logic/rules.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';

const mistakeTypes = ['Concept', 'Silly', 'Time', 'Guess'];

/// Shows a saved question photo. Tap to see it full screen.
class QImage extends StatelessWidget {
  final String id;
  final double? height;
  const QImage(this.id, {super.key, this.height});
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
        future: images.load(id),
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return SizedBox(height: height ?? 160, child: const Center(child: CircularProgressIndicator(strokeWidth: 2)));
          }
          final b = s.data;
          if (b == null) {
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
                      body: InteractiveViewer(maxScale: 5, child: Center(child: Image.memory(b))),
                    ))),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: height ?? 260),
                child: Image.memory(b, fit: BoxFit.contain, width: double.infinity),
              ),
            ),
          );
        },
      );
}

Future<void> mistakeDialog(BuildContext context, {Doc? m, String? chapterId, String? subjectId, String? mockId, String? section}) async {
  final q = TextEditingController(text: m?['question'] ?? '');
  final right = TextEditingController(text: m?['right'] ?? '');
  final why = TextEditingController(text: m?['why'] ?? '');
  var type = (m?['type'] ?? 'Concept') as String;
  var subj = (m?['subjectId'] ?? subjectId) as String?;
  var chap = (m?['chapterId'] ?? chapterId) as String?;
  var imageId = m?['imageId'] as String?;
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
                  QImage(imageId!, height: 180),
                  TextButton(onPressed: () => set(() => imageId = null), child: const Text('Photo hatao', style: TextStyle(color: cRed))),
                ] else
                  Row(children: [
                    Expanded(child: Btn(busy ? 'Ruko…' : '📷 Camera', ghost: true, expand: true, onTap: busy ? null : () => pick(true))),
                    const SizedBox(width: 8),
                    Expanded(child: Btn(busy ? 'Ruko…' : '🖼️ Gallery', ghost: true, expand: true, onTap: busy ? null : () => pick(false))),
                  ]),
                const SizedBox(height: 10),
                TextField(controller: q, maxLines: 3, decoration: const InputDecoration(hintText: 'Question (text) — photo di hai to chhota sa likh do')),
                const SizedBox(height: 8),
                TextField(controller: why, maxLines: 2, decoration: const InputDecoration(hintText: 'Maine kya galti ki thi?')),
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
        if (m['imageId'] is String) Padding(padding: const EdgeInsets.only(bottom: 8), child: QImage(m['imageId'], height: 200)),
        if ('${m['question'] ?? ''}'.isNotEmpty) Text('${m['question']}', style: ts(14, w: FontWeight.w600, h: 1.4)),
        const SizedBox(height: 6),
        if ('${m['mine'] ?? ''}'.isNotEmpty) Text('❌ Mera: ${m['mine']}', style: ts(12.5, c: cRed)),
        if ('${m['why'] ?? ''}'.isNotEmpty) Text('⚠️ Galti: ${m['why']}', style: ts(12.5, c: cAmber, h: 1.4)),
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
            if (m['imageId'] is String) Padding(padding: const EdgeInsets.only(bottom: 10), child: QImage(m['imageId'], height: 340)),
            if ('${m['question'] ?? ''}'.isNotEmpty) Text('${m['question']}', style: ts(16, w: FontWeight.w600, h: 1.45)),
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

class MistakesPage extends StatefulWidget {
  const MistakesPage({super.key});
  @override
  State<MistakesPage> createState() => _MistakesPageState();
}

class _MistakesPageState extends State<MistakesPage> {
  int status = 0; // 0 open, 1 fixed, 2 all
  int source = 0; // 0 all, 1 practice, 2 mock
  String? subj;

  @override
  Widget build(BuildContext context) {
    watch(context);
    final subs = subjects();
    final l = store.all('mistakes', (m) {
      if (status == 0 && m['fixed'] == true) return false;
      if (status == 1 && m['fixed'] != true) return false;
      if (source == 1 && m['source'] == 'mock') return false;
      if (source == 2 && m['source'] != 'mock') return false;
      if (subj != null && m['subjectId'] != subj) return false;
      return true;
    });
    l.sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
    final all = store.all('mistakes');
    final open = all.where((m) => m['fixed'] != true).length;
    final types = {for (final t in mistakeTypes) t: all.where((m) => m['type'] == t && m['fixed'] != true).length};
    return PageBody([
      PageHeader('📕 Mistake Notebook', subtitle: '$open khuli galtiyan · ${all.length - open} fixed', actions: [
        Btn('▶ Practice (${l.length})', color: cViolet, onTap: l.isEmpty ? null : () => openPractice(context, l.reversed.toList())),
        Btn('+ Galti', onTap: () => mistakeDialog(context)),
      ]),
      if (all.isNotEmpty)
        SCard(
          child: Wrap(spacing: 18, runSpacing: 8, children: [
            for (final e in types.entries)
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('${e.value}', style: ts(20, w: FontWeight.w800)),
                Text('${e.key} galtiyan', style: ts(11, c: P.muted)),
              ]),
          ]),
        ),
      const Alert('▶ Practice: filter ke hisaab se saare galat questions ek-ek karke aayenge. 2 baar lagatar sahi = Fixed.', color: cViolet),
      Wrap(spacing: 14, runSpacing: 10, children: [
        FilterChips(const ['Khuli', 'Fixed', 'Sab'], status, (i) => setState(() => status = i)),
        FilterChips(const ['Sab source', 'Practice', 'Mock'], source, (i) => setState(() => source = i)),
        FilterChips(['Sab subjects', for (final s in subs) '${s['name']}'], subj == null ? 0 : subs.indexWhere((s) => s['id'] == subj) + 1,
            (i) => setState(() => subj = i == 0 ? null : subs[i - 1]['id'])),
      ]),
      if (l.isEmpty)
        SCard(child: Text(all.isEmpty ? 'Abhi koi galti nahi likhi. Chapter ke "Galtiyan" tab se ya yahan "+ Galti" se save karo.' : 'Is filter mein kuch nahi.', style: ts(13, c: P.muted))),
      for (final m in l) MistakeCard(m, key: ValueKey(m['id'])),
      if (subs.isEmpty) Btn('Pehle subjects add karo', ghost: true, onTap: () => Shell.of(context)?.go(1)),
    ]);
  }
}
