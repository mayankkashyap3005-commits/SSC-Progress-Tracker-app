import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../celebrate.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../shell.dart';
import '../widgets/common.dart';

class PlanPage extends StatefulWidget {
  const PlanPage({super.key});
  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  int day = 1; // 0 aaj, 1 kal

  String get key => day == 0 ? todayKey : tomorrowKey;

  @override
  Widget build(BuildContext context) {
    watch(context);
    final l = targetsOn(key);
    final planned = l.fold<int>(0, (a, t) => a + ((t['minutes'] ?? 0) as num).toInt());
    final left = targetsOn(todayKey).where((t) => t['done'] != true).toList();
    final d = day == 0 ? today() : today().add(const Duration(days: 1));
    return PageBody([
      PageHeader('✅ Plan kal', subtitle: '${daysShort[d.weekday - 1]}, ${fmtDateLong(d)} ka plan', actions: [
        SizedBox(width: 200, child: Seg(const ['Aaj', 'Kal'], day, (i) => setState(() => day = i))),
      ]),
      RGrid([
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            H3('Targets', trailing: Text('${l.where((t) => t['done'] == true).length}/${l.length}', style: ts(12, c: P.muted))),
            if (l.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Abhi koi target nahi. Neeche se add karo.', style: ts(12.5, c: P.muted))),
            for (final t in l) _row(t),
            const SizedBox(height: 8),
            Ghost('+ Apna target', () => _addCustom()),
            if (day == 1 && left.isNotEmpty) ...[
              const SizedBox(height: 10),
              Btn('↪ Aaj ke ${left.length} adhoore target kal mein daalo', ghost: true, expand: true, onTap: () {
                for (final t in left) {
                  addTarget(tomorrowKey, '${t['title']}', chapterId: t['chapterId'], kind: '${t['kind'] ?? 'study'}', minutes: ((t['minutes'] ?? 30) as num).toInt(), carried: t['id']);
                  store.update('targets', t['id'], {'carriedTo': tomorrowKey});
                }
                toast(context, '${left.length} target kal mein shift');
              }),
            ],
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SCard(
            child: Row(children: [
              Ring(dailyTarget == 0 ? 0 : planned / dailyTarget, size: 96, stroke: 10, center: Text(fmtHours(planned), style: ts(15, w: FontWeight.w800))),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Planned time', style: ts(13, w: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Daily target ${fmtHours(dailyTarget)}. ${planned < dailyTarget ? '${fmtMin(dailyTarget - planned)} aur plan karo.' : 'Plan poora hai 👍'}',
                      style: ts(12, c: P.muted, h: 1.4)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _suggestions(l),
        ]),
      ], flex: const [3, 2]),
    ]);
  }

  Widget _row(Doc t) {
    final kindColor = t['kind'] == 'revision' ? cViolet : (t['kind'] == 'mock' ? cPink : P.accent);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: P.input, borderRadius: BorderRadius.circular(12), border: Border.all(color: P.border)),
      child: Row(children: [
        GestureDetector(
          onTap: () => tickTarget(context, t['id']),
          child: Icon(t['done'] == true ? Icons.check_circle : Icons.radio_button_unchecked, color: t['done'] == true ? cGreen : P.muted, size: 21),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${t['title']}', style: ts(13.5, w: FontWeight.w600, deco: t['done'] == true ? TextDecoration.lineThrough : null)),
            const SizedBox(height: 3),
            Wrap(spacing: 6, children: [
              Pill('${t['kind'] ?? 'study'}', kindColor, size: 10),
              if (t['carried'] != null) Pill('kal se aaya', cAmber, size: 10),
            ]),
          ]),
        ),
        GestureDetector(
          onTap: () async {
            final tm = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 7, minute: 0));
            if (tm != null) store.update('targets', t['id'], {'time': '${tm.hour.toString().padLeft(2, '0')}:${tm.minute.toString().padLeft(2, '0')}'});
          },
          child: SmallChip(t['time'] == null ? '🕒' : '${t['time']}'),
        ),
        const SizedBox(width: 6),
        PopupMenuButton<int>(
          tooltip: 'Time',
          initialValue: ((t['minutes'] ?? 30) as num).toInt(),
          onSelected: (v) => store.update('targets', t['id'], {'minutes': v}),
          itemBuilder: (c) => [for (final m in [15, 30, 45, 60, 90, 120, 180]) PopupMenuItem(value: m, child: Text(fmtMin(m)))],
          child: SmallChip(fmtMin((t['minutes'] ?? 30) as num)),
        ),
        IconButton(icon: Icon(Icons.close, size: 17, color: P.muted), onPressed: () => store.delete('targets', t['id'])),
      ]),
    );
  }

  Future<void> _addCustom() async {
    final v = await askText(context, 'Naya target', hint: 'jaise: 50 reasoning questions');
    if (v != null && v.isNotEmpty) addTarget(key, v);
  }

  Widget _suggestions(List<Doc> l) {
    final have = l.map((t) => t['chapterId']).whereType<String>().toSet();
    final sug = <(Doc, String, String)>[]; // chapter, kind, why
    for (final r in revisionDue()) {
      if (!have.contains(r.chapter['id'])) sug.add((r.chapter, 'revision', r.overdueDays > 0 ? 'revision late' : 'revision due'));
    }
    for (final ch in store.all('chapters', (c) => chapterStatus(c) == 'ip')) {
      if (!have.contains(ch['id']) && !sug.any((s) => s.$1['id'] == ch['id'])) sug.add((ch, 'study', 'chal raha hai'));
    }
    for (final ch in store.all('chapters', (c) => c['level'] == 'weak')) {
      if (!have.contains(ch['id']) && !sug.any((s) => s.$1['id'] == ch['id'])) sug.add((ch, 'practice', 'weak'));
    }
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H3('💡 Suggestions'),
        if (sug.isEmpty) Text('Koi suggestion nahi. Subjects mein chapters add karo.', style: ts(12.5, c: P.muted)),
        for (final s in sug.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s.$1['name']}', style: ts(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${store.get('subjects', s.$1['subjectId'] ?? '')?['name'] ?? ''} · ${s.$3}', style: ts(11, c: P.muted)),
                ]),
              ),
              Btn('+', small: true, onTap: () => addTarget(key, '${s.$1['name']}', chapterId: s.$1['id'], kind: s.$2)),
            ]),
          ),
      ]),
    );
  }
}
