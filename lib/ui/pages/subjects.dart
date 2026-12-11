import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import 'chapter.dart';

const statusNames = {'ns': 'Not started', 'ip': 'In progress', 'done': 'Done'};
const statusColors = {'ns': Color(0xFF9C9C9C), 'ip': cAmber, 'done': cGreen};

String guessEmoji(String name) {
  final n = name.toLowerCase();
  if (n.contains('math') || n.contains('quant') || n.contains('ganit')) return '➗';
  if (n.contains('reason')) return '🧩';
  if (n.contains('english')) return '🔤';
  if (n.contains('hindi')) return '📝';
  if (n.contains('gk') || n.contains('general') || n.contains('awareness')) return '🌏';
  if (n.contains('history') || n.contains('itihas')) return '🏛️';
  if (n.contains('polity')) return '⚖️';
  if (n.contains('geo')) return '🗺️';
  if (n.contains('science')) return '🔬';
  if (n.contains('computer')) return '💻';
  if (n.contains('current')) return '📰';
  if (n.contains('econom')) return '💹';
  if (n.contains('jharkhand') || n.contains('state')) return '🏞️';
  return '📘';
}

Future<void> addSubjectDialog(BuildContext context) async {
  final v = await askText(context, 'Naya subject', hint: 'jaise: Reasoning');
  if (v == null || v.isEmpty) return;
  store.add('subjects', {'name': v, 'emoji': guessEmoji(v), 'order': subjects().length});
}

class SubjectsPage extends StatefulWidget {
  const SubjectsPage({super.key});
  @override
  State<SubjectsPage> createState() => _SubjectsPageState();
}

class _SubjectsPageState extends State<SubjectsPage> {
  String? sel;
  int filter = 0; // 0 all, 1 weak, 2 revision due

  @override
  Widget build(BuildContext context) {
    watch(context);
    final subs = subjects();
    if (sel == null || subs.every((s) => s['id'] != sel)) sel = subs.isEmpty ? null : subs.first['id'];
    final idx = subs.indexWhere((s) => s['id'] == sel);
    final s = idx < 0 ? null : subs[idx];
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return ListView(
      padding: EdgeInsets.fromLTRB(narrow ? 14 : 28, narrow ? 14 : 22, narrow ? 14 : 28, 28),
      children: [
        PageHeader('Subjects', subtitle: 'Card pe tap = detail · ⋮⋮ pakad ke upar/neeche ya dusre column mein le jao', actions: [
          Btn('+ Subject', onTap: () => addSubjectDialog(context)),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var i = 0; i < subs.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() => sel = subs[i]['id']),
                  onLongPress: () => _subjectMenu(subs[i]),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: subs[i]['id'] == sel ? subjectColor(i).withValues(alpha: .2) : P.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: subs[i]['id'] == sel ? subjectColor(i) : P.border),
                    ),
                    child: Text('${subs[i]['emoji'] ?? '📘'} ${subs[i]['name']}  ${(_pct(subs[i]['id']) * 100).round()}%',
                        style: ts(13, w: FontWeight.w600)),
                  ),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        if (s == null)
          SCard(child: Text('Koi subject nahi hai. "+ Subject" se add karo.', style: ts(13, c: P.muted)))
        else ...[
          _subjectHeader(s, idx),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: FilterChips(const ['Sab', '🔴 Weak', '🔔 Revision due'], filter, (i) => setState(() => filter = i))),
          ]),
          const SizedBox(height: 12),
          _kanban(s, idx, narrow),
        ],
      ],
    );
  }

  double _pct(String id) {
    final (d, t) = subjectUnits(id);
    return t == 0 ? 0 : d / t;
  }

  Future<void> _subjectMenu(Doc s) async {
    final r = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.edit), title: const Text('Naam badlo'), onTap: () => Navigator.pop(c, 'rename')),
          ListTile(leading: const Icon(Icons.emoji_emotions_outlined), title: const Text('Emoji badlo'), onTap: () => Navigator.pop(c, 'emoji')),
          ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: const Text('Revision ke din (is subject ke liye)'),
              subtitle: Text(revIntervals(s['id']).join(', ')),
              onTap: () => Navigator.pop(c, 'rev')),
          ListTile(leading: const Icon(Icons.delete, color: cRed), title: const Text('Subject delete karo'), onTap: () => Navigator.pop(c, 'del')),
        ]),
      ),
    );
    if (!mounted || r == null) return;
    if (r == 'rename') {
      final v = await askText(context, 'Subject ka naam', initial: '${s['name']}');
      if (v != null && v.isNotEmpty) store.update('subjects', s['id'], {'name': v});
    } else if (r == 'emoji') {
      final v = await askText(context, 'Emoji', initial: '${s['emoji'] ?? ''}');
      if (v != null && v.isNotEmpty) store.update('subjects', s['id'], {'emoji': v});
    } else if (r == 'rev') {
      final v = await askText(context, '${s['name']}: revision ke din', initial: revIntervals(s['id']).join(', '), hint: '5, 11, 21 (khali = default)');
      if (v == null) return;
      final l = parseIntervals(v);
      store.update('subjects', s['id'], {'revIntervals': l.join(',')});
      if (mounted) toast(context, l.isEmpty ? 'Default revision din lagenge' : 'Revision: ${l.join(', ')} din');
    } else if (r == 'del') {
      if (await confirm(context, '"${s['name']}" aur iske saare chapters delete ho jayenge. Pakka?')) {
        deleteSubject(s['id']);
      }
    }
  }

  Widget _subjectHeader(Doc s, int idx) {
    final c = chapterCounts(s['id']);
    final total = c.values.fold(0, (a, b) => a + b);
    final weak = chaptersOf(s['id']).where((ch) => ch['level'] == 'weak').length;
    final pie = PieChart([
      Slice(c['done']!.toDouble(), cGreen),
      Slice(c['ip']!.toDouble(), cAmber),
      Slice(c['ns']!.toDouble(), P.light ? const Color(0xFFD5D9E2) : const Color(0xFF3A3A44)),
    ], size: 96, hole: 30, center: Text('${(_pct(s['id']) * 100).round()}%', style: ts(15, w: FontWeight.w800)));
    final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Flexible(child: Text('${s['emoji'] ?? '📘'} ${s['name']}', style: ts(19, w: FontWeight.w700))),
        IconButton(icon: Icon(Icons.more_horiz, color: P.muted), onPressed: () => _subjectMenu(s)),
      ]),
      Text('$total chapters · ${c['done']} done · ${c['ip']} chal rahe · ${c['ns']} baaki${weak > 0 ? ' · $weak weak' : ''}', style: ts(12.5, c: P.muted)),
      const SizedBox(height: 10),
      Wrap(spacing: 12, children: [
        for (final k in ['done', 'ip', 'ns'])
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 9, height: 9, decoration: BoxDecoration(color: statusColors[k], borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 5),
            Text(statusNames[k]!, style: ts(11.5, c: P.muted)),
          ]),
      ]),
    ]);
    return SCard(child: Row(children: [pie, const SizedBox(width: 18), Expanded(child: info)]));
  }

  bool _pass(Doc ch) {
    if (filter == 1) return ch['level'] == 'weak';
    if (filter == 2) return revisionDue().any((r) => r.chapter['id'] == ch['id']);
    return true;
  }

  Widget _kanban(Doc s, int idx, bool narrow) {
    final chs = chaptersOf(s['id']).where(_pass).toList();
    final due = {for (final r in revisionDue()) r.chapter['id']: r};
    Widget col(String st) {
      final items = chs.where((c) => chapterStatus(c) == st).toList();
      return DragTarget<String>(
        onAcceptWithDetails: (d) => moveChapter(d.data, st, s['id']),
        builder: (ctx, cand, _) => Container(
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cand.isNotEmpty ? P.accent.withValues(alpha: .08) : P.card.withValues(alpha: P.light ? 1 : .55),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cand.isNotEmpty ? P.accent : P.border),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
              child: Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: statusColors[st], shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Expanded(child: Text(statusNames[st]!, style: ts(13, w: FontWeight.w700))),
                Text('${items.length}', style: ts(12, c: P.muted)),
              ]),
            ),
            for (final ch in items)
              DragTarget<String>(
                onWillAcceptWithDetails: (d) => d.data != ch['id'],
                onAcceptWithDetails: (d) => moveChapter(d.data, st, s['id'], beforeId: ch['id']),
                builder: (ctx, cand, _) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (cand.isNotEmpty) Container(height: 4, margin: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(color: P.accent, borderRadius: BorderRadius.circular(2))),
                    _card(ch, idx, due[ch['id']]),
                  ]),
                ),
              ),
            if (st == 'ns')
              Ghost('+ Chapter', () async {
                final v = await askText(context, 'Naya chapter', hint: 'chapter ka naam');
                if (v != null && v.isNotEmpty) {
                  store.add('chapters', {'subjectId': s['id'], 'name': v, 'order': chaptersOf(s['id']).length, 'level': 'medium', 'status': 'ns'});
                }
              }),
          ]),
        ),
      );
    }

    if (narrow) {
      return Column(children: [for (final st in ['ns', 'ip', 'done']) Padding(padding: const EdgeInsets.only(bottom: 12), child: col(st))]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: col('ns')),
      const SizedBox(width: 12),
      Expanded(child: col('ip')),
      const SizedBox(width: 12),
      Expanded(child: col('done')),
    ]);
  }

  Widget _card(Doc ch, int idx, RevDue? due) {
    final t = topicsOf(ch['id']);
    final d = t.where((x) => x['done'] == true).length;
    final body = _cardBody(ch, idx, due, t, d);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => openChapter(context, ch['id']),
          child: body,
        ),
      ),
      Draggable<String>(
        data: ch['id'],
        feedback: Material(color: Colors.transparent, child: SizedBox(width: 240, child: Opacity(opacity: .9, child: body))),
        childWhenDragging: Padding(padding: const EdgeInsets.all(8), child: Icon(Icons.drag_indicator, color: P.accent, size: 22)),
        child: Tooltip(
          message: 'Pakad ke kheecho',
          child: Padding(padding: const EdgeInsets.fromLTRB(4, 10, 0, 10), child: Icon(Icons.drag_indicator, color: P.muted, size: 22)),
        ),
      ),
    ]);
  }

  Widget _cardBody(Doc ch, int idx, RevDue? due, List<Doc> t, int d) {
    return SCard(
      padding: const EdgeInsets.all(12),
      color: P.light ? Colors.white : P.bg.withValues(alpha: .6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text('${ch['name']}', style: ts(13.5, w: FontWeight.w600))),
          if (due != null)
            Tooltip(
              message: due.overdueDays > 0 ? 'Revision ${due.overdueDays} din late' : (due.overdueDays == 0 ? 'Aaj revision' : 'Kal revision'),
              child: Text('🔔', style: TextStyle(fontSize: 14, color: due.overdueDays >= 0 ? cRed : P.muted)),
            ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          LevelPill(ch['level'] as String?),
          if ((ch['weight'] ?? 0) != 0) Pill('${ch['weight']} Q', cViolet),
          if ((ch['revCount'] ?? 0) != 0) Pill('Rev ${ch['revCount']}', P.accent),
        ]),
        if (t.isNotEmpty) ...[
          const SizedBox(height: 9),
          Row(children: [
            Expanded(child: Track(d / t.length, subjectColor(idx), height: 5)),
            const SizedBox(width: 8),
            Text('$d/${t.length}', style: ts(11, c: P.muted)),
          ]),
        ],
      ]),
    );
  }
}

void setChapterStatus(String id, String st) {
  final ch = store.get('chapters', id);
  if (ch == null) return;
  final patch = <String, dynamic>{'status': st, 'statusManual': true};
  if (st == 'done' && ch['doneAt'] == null) patch['doneAt'] = DateTime.now().toIso8601String();
  if (st != 'done') patch['doneAt'] = null;
  store.update('chapters', id, patch);
}

/// Move a chapter to a column (status) and position. [beforeId] = put it above that chapter, else at the end.
void moveChapter(String id, String st, String subjectId, {String? beforeId}) {
  final ch = store.get('chapters', id);
  if (ch == null) return;
  if (chapterStatus({...ch, 'id': id}) != st) setChapterStatus(id, st);
  final col = chaptersOf(subjectId).where((c) => c['id'] != id && chapterStatus(c) == st).map((c) => c['id'] as String).toList();
  final at = beforeId == null ? col.length : col.indexOf(beforeId);
  col.insert(at < 0 ? col.length : at, id);
  for (var i = 0; i < col.length; i++) {
    final cur = store.get('chapters', col[i]);
    if (cur != null && (cur['order'] ?? -1) != i) store.update('chapters', col[i], {'order': i});
  }
}

void deleteChapter(String id) {
  for (final c in ['topics', 'formulas', 'mistakes', 'targets']) {
    for (final d in store.all(c, (x) => x['chapterId'] == id)) {
      store.delete(c, d['id']);
    }
  }
  store.delete('chapters', id);
}

void deleteSubject(String id) {
  for (final ch in chaptersOf(id)) {
    deleteChapter(ch['id']);
  }
  store.delete('subjects', id);
}
