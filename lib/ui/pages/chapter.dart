import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'mistakes.dart';
import 'subjects.dart';

void openChapter(BuildContext context, String id) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChapterPage(id)));
}

/// Recompute doneAt after a topic change.
void refreshChapterDone(String chapterId) {
  final ch = store.get('chapters', chapterId);
  if (ch == null) return;
  final st = chapterStatus({...ch, 'id': chapterId});
  if (st == 'done' && ch['doneAt'] == null) {
    store.update('chapters', chapterId, {'doneAt': DateTime.now().toIso8601String()});
  } else if (st != 'done' && ch['doneAt'] != null) {
    store.update('chapters', chapterId, {'doneAt': null});
  }
}

String? asUrl(dynamic v) {
  final s = '${v ?? ''}'.trim();
  if (s.isEmpty) return null;
  final m = RegExp(r'https?://\S+').firstMatch(s);
  if (m != null) return m.group(0);
  if (RegExp(r'^(www\.|drive\.google|docs\.google)').hasMatch(s)) return 'https://$s';
  return null;
}

/// Opens a link outside the app (Drive app / browser).
Future<void> openLink(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'Link nahi khula. Link check karo.');
}

class ChapterPage extends StatefulWidget {
  final String id;
  const ChapterPage(this.id, {super.key});
  @override
  State<ChapterPage> createState() => _ChapterPageState();
}

class _ChapterPageState extends State<ChapterPage> {
  int tab = 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: store, builder: (c, _) => _build(c));

  Widget _build(BuildContext context) {
    final raw = store.get('chapters', widget.id);
    if (raw == null) return const BgScaffold(title: 'Chapter', body: Center(child: Text('Chapter delete ho gaya')));
    final ch = {...raw, 'id': widget.id};
    final sub = store.get('subjects', ch['subjectId'] ?? '');
    final narrow = MediaQuery.sizeOf(context).width < 900;
    final nMist = store.all('mistakes', (f) => f['chapterId'] == ch['id']).length;
    final left = _infoCol(ch);
    final right = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seg(['Topics (${topicsOf(ch['id']).length})', 'Galtiyan ($nMist)'], tab, (i) => setState(() => tab = i)),
      const SizedBox(height: 12),
      if (tab == 0) _topics(ch) else _mistakes(ch),
    ]);
    return BgScaffold(
      title: '${sub?['emoji'] ?? ''} ${ch['name']}',
      actions: [
        IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final v = await askText(context, 'Chapter ka naam', initial: '${ch['name']}');
              if (v != null && v.isNotEmpty) store.update('chapters', ch['id'], {'name': v});
            }),
        IconButton(
            icon: const Icon(Icons.delete_outline, color: cRed),
            onPressed: () async {
              if (await confirm(context, 'Chapter "${ch['name']}" delete karna hai?')) {
                deleteChapter(ch['id']);
                if (context.mounted) Navigator.pop(context);
              }
            }),
      ],
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 30), children: [
        if (narrow) ...[_notes(ch), const SizedBox(height: 12), left, const SizedBox(height: 14), right]
        else
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 340, child: Column(children: [_notes(ch), const SizedBox(height: 12), left])),
            const SizedBox(width: 16),
            Expanded(child: right),
          ]),
      ]),
    );
  }

  // ---------- notes & PYQ links ----------
  Widget _notes(Doc ch) {
    final notes = asUrl(ch['notesLink']) ?? asUrl(ch['notes']);
    final pyq = asUrl(ch['pyqLink']);
    Widget linkRow(String label, String emoji, String key, String? url, String viewText) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: url != null
              ? Row(children: [
                  Expanded(child: Btn('$emoji  $viewText', expand: true, onTap: () => openLink(context, url))),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Link badlo',
                    icon: Icon(Icons.edit_outlined, size: 19, color: P.muted),
                    onPressed: () => _editLink(ch, key, label, url),
                  ),
                ])
              : Ghost('+ $label ka link daalo (Drive)', () => _editLink(ch, key, label, '')),
        );
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H3('📄 Notes & PYQ'),
        linkRow('Short notes', '📄', 'notesLink', notes, 'View short notes'),
        linkRow('PYQ', '📝', 'pyqLink', pyq, 'View PYQ'),
      ]),
    );
  }

  Future<void> _editLink(Doc ch, String key, String label, String cur) async {
    final v = await askText(context, '$label ka link', initial: cur, hint: 'Drive se "Copy link" karke yahan paste karo');
    if (v == null) return;
    if (v.isEmpty) {
      store.update('chapters', ch['id'], {key: '', if (key == 'notesLink') 'notes': ''});
      return;
    }
    final u = asUrl(v);
    if (u == null) {
      if (mounted) toast(context, 'Ye link sahi nahi lag raha. https:// se shuru hona chahiye.');
      return;
    }
    store.update('chapters', ch['id'], {key: u, if (key == 'notesLink') 'notes': ''});
  }

  Widget _infoCol(Doc ch) {
    final st = chapterStatus(ch);
    final lastRev = parseDate(ch['lastRevised']);
    final next = nextRevisionDate(ch);
    final ints = revIntervals(ch['subjectId'] as String?);
    final rc = ((ch['revCount'] ?? 0) as num).toInt();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H3('Status'),
          Seg(const ['Not started', 'In progress', 'Done'], ['ns', 'ip', 'done'].indexOf(st), (i) => setChapterStatus(ch['id'], ['ns', 'ip', 'done'][i]),
              activeColor: statusColors[st]),
          const SizedBox(height: 14),
          const H3('Level'),
          Seg(const ['Weak', 'Medium', 'Good'], ['weak', 'medium', 'good'].indexOf((ch['level'] ?? 'medium') as String),
              (i) => store.update('chapters', ch['id'], {'level': ['weak', 'medium', 'good'][i]}),
              activeColor: levelColor(ch['level'] as String?)),
        ]),
      ),
      const SizedBox(height: 12),
      SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H3('Revision'),
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$rc baar', style: ts(20, w: FontWeight.w800)),
                Text(lastRev == null ? 'Abhi tak revise nahi kiya' : 'Last: ${fmtDate(lastRev)} (${daysBetween(lastRev, today())} din pehle)',
                    style: ts(11.5, c: P.muted)),
              ]),
            ),
            Btn('✓ Revised', color: cGreen, onTap: () {
              markRevised(ch['id']);
              toast(context, 'Revision count badh gaya');
            }),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text('Count theek karo', style: ts(12.5, c: P.muted))),
            StepperBox('$rc', () {
              if (rc > 0) store.update('chapters', ch['id'], {'revCount': rc - 1});
            }, () => store.update('chapters', ch['id'], {'revCount': rc + 1})),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < ints.length; i++)
              Pill('${i < rc ? '✓ ' : ''}${ints[i]} din', i < rc ? cGreen : (i == rc ? cAmber : P.muted)),
          ]),
          const SizedBox(height: 6),
          Text(
              st != 'done'
                  ? 'Chapter Done karte hi ${ints.join(', ')} din pe revision reminder aayega.'
                  : (next == null ? '' : 'Agla revision: ${fmtDateLong(next)}${ch['nextRev'] != null ? ' (aapne set kiya)' : ''}${daysBetween(today(), next) <= 0 ? ' · aaj ke targets mein hai' : ''}'),
              style: ts(11.5, c: P.muted)),
          if (st == 'done') ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Btn('📅 Agla revision date badlo', ghost: true, small: true, onTap: () async {
                final d = await showDatePicker(
                    context: context, initialDate: next ?? today(), firstDate: today().subtract(const Duration(days: 30)), lastDate: today().add(const Duration(days: 400)));
                if (d != null) store.update('chapters', ch['id'], {'nextRev': dkey(d)});
              }),
              if (ch['nextRev'] != null)
                Btn('↺ Default (${ints.join('/')} din)', ghost: true, small: true, onTap: () => store.update('chapters', ch['id'], {'nextRev': null})),
            ]),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      SCard(
        child: Row(children: [
          Expanded(child: Text('Exam weightage (avg questions)', style: ts(13))),
          StepperBox('${ch['weight'] ?? 0}', () {
            final v = ((ch['weight'] ?? 0) as num).toInt();
            if (v > 0) store.update('chapters', ch['id'], {'weight': v - 1});
          }, () => store.update('chapters', ch['id'], {'weight': ((ch['weight'] ?? 0) as num).toInt() + 1})),
        ]),
      ),
    ]);
  }

  Widget _topics(Doc ch) {
    final t = topicsOf(ch['id']);
    final d = t.where((x) => x['done'] == true).length;
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        H3('Topics', trailing: Text('$d/${t.length} done', style: ts(12, c: P.muted))),
        if (t.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Track(d / t.length, cGreen)),
        for (final x in t)
          Row(children: [
            Checkbox(
              value: x['done'] == true,
              activeColor: cGreen,
              onChanged: (v) {
                store.update('topics', x['id'], {'done': v == true});
                store.update('chapters', ch['id'], {'statusManual': false});
                refreshChapterDone(ch['id']);
              },
            ),
            Expanded(
              child: Text('${x['name']}', style: ts(13.5, c: x['done'] == true ? P.muted : P.text, deco: x['done'] == true ? TextDecoration.lineThrough : null)),
            ),
            IconButton(
                icon: Icon(Icons.close, size: 17, color: P.muted),
                onPressed: () {
                  store.delete('topics', x['id']);
                  refreshChapterDone(ch['id']);
                }),
          ]),
        const SizedBox(height: 6),
        Ghost('+ Topic', () async {
          final v = await askText(context, 'Naya topic', hint: 'ek ya zyada, comma se alag karo');
          if (v == null || v.isEmpty) return;
          var o = t.length;
          for (final name in v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty)) {
            store.add('topics', {'chapterId': ch['id'], 'name': name, 'done': false, 'order': o++});
          }
          store.update('chapters', ch['id'], {'statusManual': false});
          refreshChapterDone(ch['id']);
        }),
      ]),
    );
  }

  Widget _mistakes(Doc ch) {
    final l = store.all('mistakes', (m) => m['chapterId'] == ch['id']);
    l.sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Btn('+ Galat question save karo', onTap: () => mistakeDialog(context, chapterId: ch['id'], subjectId: ch['subjectId']))),
        if (l.isNotEmpty) ...[
          const SizedBox(width: 8),
          Btn('▶ Practice', color: cViolet, onTap: () => openPractice(context, l)),
        ],
      ]),
      const SizedBox(height: 12),
      if (l.isEmpty) Text('Is chapter ke galat questions yahan save karo: photo ya text, aur kya galti hui thi.', style: ts(12.5, c: P.muted)),
      for (final m in l) Padding(padding: const EdgeInsets.only(bottom: 10), child: MistakeCard(m)),
    ]);
  }
}
