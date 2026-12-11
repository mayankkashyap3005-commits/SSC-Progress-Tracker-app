import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../shell.dart';
import '../celebrate.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    watch(context);
    final subs = subjects();
    final (done, total) = overallUnits();
    final pct = total == 0 ? 0 : (done * 100 / total).round();
    final pace = syllabusPace();
    final h = DateTime.now().hour;
    final hello = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
    return PageBody([
      PageHeader('$hello 👋', subtitle: '${store.s<String>('examName', 'SSSC 2027')} · ${fmtDateLong(today())}', actions: [
        StatChip('⏳ ${daysLeft()} din bache', fg: cAmber),
        GestureDetector(onTap: () => tapStreak(context), child: StatChip('🔥 ${streak()} din streak${checkedInToday() ? ' ✓' : ' · tap'}')),
        const SyncChip(),
      ]),
      SCard(
        gradient: LinearGradient(colors: [P.accent.withValues(alpha: .25), cViolet.withValues(alpha: .18)]),
        child: Row(children: [
          const Text('💬', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(child: Text(quoteOfDay(), style: ts(14, w: FontWeight.w600, style: FontStyle.italic))),
        ]),
      ),
      if (pace.remaining > 0 && !pace.onTrack && store.all('chapters').isNotEmpty)
        Alert('⚠️ Syllabus vs time: ${pace.remaining} chapters bache, ${pace.studyDays} din (last 30 din revision ke liye). '
            'Roz ~${pace.perDay.toStringAsFixed(1)} chapter chahiye. Is hafte ${pace.doneThisWeek}/${pace.neededThisWeek} hue.'),
      if (subs.isEmpty)
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Shuru karo 🚀', style: ts(17, w: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Pehle Subjects page pe apne subjects aur chapters add karo.', style: ts(13, c: P.muted)),
            const SizedBox(height: 12),
            Btn('Subjects kholo', onTap: () => Shell.of(context)?.go(1)),
          ]),
        ),
      RGrid([
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const H3('Overall syllabus'),
            Center(
              child: PieChart([
                for (var i = 0; i < subs.length; i++) Slice(subjectUnits(subs[i]['id']).$1.toDouble(), subjectColor(i)),
                Slice((total - done).toDouble(), P.light ? const Color(0xFFE6E9F0) : const Color(0xFF2C2C36)),
              ], size: 170, hole: 52, center: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$pct%', style: ts(26, w: FontWeight.w800)),
                Text('done', style: ts(11, c: P.muted)),
              ])),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 6, children: [
              for (var i = 0; i < subs.length; i++)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: subjectColor(i), borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 5),
                  Text('${subs[i]['name']}', style: ts(11.5, c: P.muted)),
                ]),
            ]),
          ]),
        ),
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const H3('Subject-wise progress'),
            if (subs.isEmpty) Text('Koi subject nahi', style: ts(12, c: P.muted)),
            for (var i = 0; i < subs.length; i++) _subjectBar(context, subs[i], i),
          ]),
        ),
      ], flex: const [2, 3]),
      RGrid([
        const TodayTargetsCard(),
        _revisionCard(context),
        _weekCard(),
      ]),
      RGrid([_reportCard(), _badgesCard()], flex: const [3, 2]),
    ]);
  }

  Widget _subjectBar(BuildContext context, Doc s, int i) {
    final (d, t) = subjectUnits(s['id']);
    final p = t == 0 ? 0.0 : d / t;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Shell.of(context)?.go(1),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${s['emoji'] ?? '📘'}  ', style: ts(13)),
            Expanded(child: Text('${s['name']}', style: ts(13, w: FontWeight.w600))),
            Text('${(p * 100).round()}%', style: ts(12, c: P.muted)),
          ]),
          const SizedBox(height: 6),
          Track(p, subjectColor(i)),
        ]),
      ),
    );
  }

  Widget _revisionCard(BuildContext context) {
    final due = revisionDue();
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('🔔 Revision due', trailing: due.isEmpty ? null : Pill('${due.length}', cRed)),
        if (due.isEmpty) Text('Sab revision time pe hai 👍', style: ts(12.5, c: P.muted)),
        for (final r in due.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(children: [
              Container(width: 4, height: 30, color: r.overdueDays > 0 ? cRed : (r.overdueDays == 0 ? cAmber : P.border)),
              const SizedBox(width: 9),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r.chapter['name']}', style: ts(13, w: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                      '${r.subject?['name'] ?? ''} · ${r.sinceDays} din pehle · ${r.overdueDays > 0 ? '${r.overdueDays} din late' : (r.overdueDays == 0 ? 'aaj' : 'kal')}',
                      style: ts(11, c: P.muted)),
                ]),
              ),
              Btn('✓', small: true, color: cGreen, onTap: () {
                markRevised(r.chapter['id']);
                toast(context, 'Revised mark ho gaya');
              }),
            ]),
          ),
      ]),
    );
  }

  Widget _weekCard() {
    final mon = mondayOf(today());
    final mins = List.generate(7, (i) => minutesOn(dkey(mon.add(Duration(days: i)))));
    final tot = mins.fold(0, (a, b) => a + b);
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('Is hafte', trailing: Text(fmtHours(tot), style: ts(13, w: FontWeight.w700))),
        BarChart([
          for (var i = 0; i < 7; i++)
            BarDatum(daysShort[i][0], mins[i] / 60, mins[i] >= dailyTarget ? cGreen : P.accent, highlight: i == today().weekday - 1),
        ], height: 130, targetLine: dailyTarget / 60, targetLabel: fmtHours(dailyTarget), maxValue: 8),
      ]),
    );
  }

  Widget _reportCard() {
    final r = weekReport(mondayOf(today()).subtract(const Duration(days: 7)));
    String delta(num a, num b) => a >= b ? '▲' : '▼';
    Widget row(String k, String v, [String? d, bool good = true]) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text(k, style: ts(12.5, c: P.muted))),
            Text(v, style: ts(13, w: FontWeight.w700)),
            if (d != null) Padding(padding: const EdgeInsets.only(left: 6), child: Text(d, style: ts(11, c: good ? cGreen : cRed))),
          ]),
        );
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('📊 Weekly report · pichla hafta'),
        row('Padhai', fmtHours(r.minutes), '${delta(r.minutes, r.prevMinutes)} ${fmtHours(r.prevMinutes)} se', r.minutes >= r.prevMinutes),
        row('Chapters done', '${r.chapters}', '${delta(r.chapters, r.prevChapters)} ${r.prevChapters} se', r.chapters >= r.prevChapters),
        row('Revisions', '${r.revisions}'),
        row('Best mock', r.bestMock == null ? '-' : '${r.bestMock}'),
        row('Best din', r.bestDay == '-' ? '-' : '${r.bestDay} · ${fmtMin(r.bestDayMin)}'),
        row('Weak section', r.weak),
      ]),
    );
  }

  Widget _badgesCard() => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H3('🏅 Badges', trailing: Text('${badgeList().where((b) => badgeUnlocked(b['id'])).length}/${badgeList().length}', style: ts(12, c: P.muted))),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final b in badgeList())
              Tooltip(
                message: '${b['name']}: ${badgeProgress(b).$2}',
                child: Opacity(
                  opacity: badgeUnlocked(b['id']) ? 1 : .3,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: P.input, borderRadius: BorderRadius.circular(14), border: Border.all(color: P.border)),
                    alignment: Alignment.center,
                    child: Text('${b['emoji']}', style: const TextStyle(fontSize: 24)),
                  ),
                ),
              ),
          ]),
        ]),
      );
}

/// Today's targets list with tick + add + "Plan kal" link. Used on dashboard.
class TodayTargetsCard extends StatelessWidget {
  const TodayTargetsCard({super.key});
  @override
  Widget build(BuildContext context) {
    watch(context);
    final l = targetsOn(todayKey);
    final d = l.where((t) => t['done'] == true).length;
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3("Today's targets", trailing: Text('$d/${l.length}', style: ts(12, c: P.muted))),
        if (l.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Aaj ke liye koi target nahi', style: ts(12.5, c: P.muted))),
        for (final t in l)
          InkWell(
            onTap: () => tickTarget(context, t['id']),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Icon(t['done'] == true ? Icons.check_circle : Icons.radio_button_unchecked, size: 19, color: t['done'] == true ? cGreen : P.muted),
                const SizedBox(width: 9),
                Expanded(
                  child: Text('${t['title']}',
                      style: ts(13, c: t['done'] == true ? P.muted : P.text, deco: t['done'] == true ? TextDecoration.lineThrough : null)),
                ),
                if (t['time'] != null) Text('${t['time']}', style: ts(11, c: P.muted)),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Ghost('+ Target', () async {
            final v = await askText(context, 'Aaj ka target', hint: 'jaise: Polity ch 3 padhna');
            if (v != null && v.isNotEmpty) addTarget(todayKey, v);
          })),
          const SizedBox(width: 8),
          Btn('Plan kal →', ghost: true, small: true, onTap: () => Shell.of(context)?.go(2)),
        ]),
      ]),
    );
  }
}

