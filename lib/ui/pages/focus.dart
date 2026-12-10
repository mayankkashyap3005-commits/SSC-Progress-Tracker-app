import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../theme.dart';
import '../widgets/charts.dart';
import '../shell.dart';
import '../widgets/common.dart';

int subjMinutes(String date, String sid) => ((store.get('subjtime', '${date}_$sid')?['minutes'] ?? 0) as num).toInt();

void addSubjMinutes(String date, String sid, int delta) {
  final cur = subjMinutes(date, sid);
  final nv = max(0, cur + delta);
  store.put('subjtime', '${date}_$sid', {'date': date, 'subjectId': sid, 'minutes': nv});
  addMinutes(date, nv - cur);
}

class FocusPage extends StatefulWidget {
  const FocusPage({super.key});
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  DateTime month = DateTime(today().year, today().month);

  @override
  Widget build(BuildContext context) {
    watch(context);
    final t = minutesOn(todayKey), y = minutesOn(yesterdayKey);
    final diff = t - y;
    final burn = burnoutAlert();
    return PageBody([
      PageHeader('⏱️ Focus Log', subtitle: 'Roz kitna padha, kal se compare', actions: [StatChip('🔥 ${streak()} din streak')]),
      if (burn != null) Alert('🧠 $burn', color: cRed),
      RGrid([
        SCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const H3('Kal vs Aaj'),
            Row(children: [
              Expanded(child: _dayBox('Kal', yesterdayKey, y, P.muted)),
              const SizedBox(width: 12),
              Expanded(child: _dayBox('Aaj', todayKey, t, P.accent)),
            ]),
            const SizedBox(height: 12),
            Text(diff == 0 ? 'Kal jitna hi' : (diff > 0 ? '▲ Kal se ${fmtMin(diff)} zyada 💪' : '▼ Kal se ${fmtMin(-diff)} kam'),
                style: ts(13, w: FontWeight.w700, c: diff >= 0 ? cGreen : cRed)),
          ]),
        ),
        SCard(
          child: Column(children: [
            const H3('Daily target'),
            Ring(dailyTarget == 0 ? 0 : t / dailyTarget, size: 140, stroke: 13, center: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(fmtMin(t), style: ts(20, w: FontWeight.w800)),
              Text('/ ${fmtHours(dailyTarget)}', style: ts(11, c: P.muted)),
            ])),
            const SizedBox(height: 8),
            Text(t >= dailyTarget ? 'Target poora! 🎉' : '${fmtMin(dailyTarget - t)} aur', style: ts(12, c: P.muted)),
          ]),
        ),
        _weekBars(),
      ], flex: const [3, 2, 3]),
      RGrid([_heatmap(), _subjectSplit()]),
      RGrid([_sleep(), _weeksFeed()]),
      _badges(),
    ]);
  }

  Widget _dayBox(String label, String key, int m, Color c) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: P.input, borderRadius: BorderRadius.circular(14), border: Border.all(color: P.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: ts(12, c: P.muted)),
          const SizedBox(height: 4),
          Text(fmtMin(m), style: ts(24, w: FontWeight.w800, c: c)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            SmallChip('−15m', onTap: () => addMinutes(key, -15)),
            SmallChip('+15m', onTap: () => addMinutes(key, 15), bg: P.accent.withValues(alpha: .2)),
            SmallChip('+1h', onTap: () => addMinutes(key, 60), bg: P.accent.withValues(alpha: .2)),
          ]),
        ]),
      );

  Widget _weekBars() {
    final mon = mondayOf(today());
    final mins = List.generate(7, (i) => minutesOn(dkey(mon.add(Duration(days: i)))));
    final tot = mins.fold(0, (a, b) => a + b);
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('Is hafte', trailing: Text('${fmtHours(tot)} / ${fmtHours(dailyTarget * 7)}', style: ts(12, c: P.muted))),
        BarChart([
          for (var i = 0; i < 7; i++)
            BarDatum(daysShort[i].substring(0, 2), mins[i] / 60, mins[i] >= dailyTarget ? cGreen : (mins[i] >= dailyTarget / 2 ? P.accent : cAmber),
                top: mins[i] == 0 ? null : fmtHours(mins[i]), highlight: i == today().weekday - 1),
        ], height: 150, targetLine: dailyTarget / 60, targetLabel: '${fmtHours(dailyTarget)} target', maxValue: max(6, dailyTarget / 60 + 2)),
      ]),
    );
  }

  Widget _heatmap() {
    final first = month;
    final daysIn = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    Color cell(int m) {
      if (m == 0) return P.light ? const Color(0xFFE6E9F0) : const Color(0xFF22222A);
      final r = m / max(1, dailyTarget);
      if (r < .5) return cGreen.withValues(alpha: .3);
      if (r < 1) return cGreen.withValues(alpha: .6);
      return cGreen;
    }

    final monthTot = List.generate(daysIn, (i) => minutesOn(dkey(DateTime(month.year, month.month, i + 1)))).fold(0, (a, b) => a + b);
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('${monthsShort[month.month - 1]} ${month.year} · ${fmtHours(monthTot)}',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.chevron_left, color: P.muted), onPressed: () => setState(() => month = DateTime(month.year, month.month - 1))),
              IconButton(visualDensity: VisualDensity.compact, icon: Icon(Icons.chevron_right, color: P.muted), onPressed: () => setState(() => month = DateTime(month.year, month.month + 1))),
            ])),
        Row(children: [for (final d in daysShort) Expanded(child: Center(child: Text(d[0], style: ts(10, c: P.muted))))]),
        const SizedBox(height: 6),
        for (var r = 0; r < ((lead + daysIn) / 7).ceil(); r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: Builder(builder: (_) {
                      final d = r * 7 + c - lead + 1;
                      if (d < 1 || d > daysIn) return const SizedBox(height: 30);
                      final k = dkey(DateTime(month.year, month.month, d));
                      return Tooltip(
                        message: '$d ${monthsShort[month.month - 1]}: ${fmtMin(minutesOn(k))}',
                        child: Container(
                          height: 30,
                          decoration: BoxDecoration(
                            color: cell(minutesOn(k)),
                            borderRadius: BorderRadius.circular(6),
                            border: k == todayKey ? Border.all(color: P.text, width: 1.5) : null,
                          ),
                          alignment: Alignment.center,
                          child: Text('$d', style: ts(10, c: P.light ? P.text : Colors.white70)),
                        ),
                      );
                    }),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: 8),
        Row(children: [
          Text('Kam ', style: ts(10, c: P.muted)),
          for (final m in [0, 1, dailyTarget ~/ 2 + 1, dailyTarget]) Container(width: 12, height: 12, margin: const EdgeInsets.only(right: 3), decoration: BoxDecoration(color: cell(m), borderRadius: BorderRadius.circular(3))),
          Text(' Target+', style: ts(10, c: P.muted)),
        ]),
      ]),
    );
  }

  Widget _subjectSplit() {
    final subs = subjects();
    final weekStart = mondayOf(today());
    final weekBySub = {
      for (final s in subs)
        s['id']: List.generate(7, (i) => subjMinutes(dkey(weekStart.add(Duration(days: i))), s['id'])).fold(0, (a, b) => a + b)
    };
    final tot = weekBySub.values.fold(0, (a, b) => a + b);
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('Subject split · aaj (+15m) aur is hafte'),
        if (subs.isEmpty) Text('Subjects add karo', style: ts(12, c: P.muted)),
        if (tot > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Row(children: [
                for (var i = 0; i < subs.length; i++)
                  if (weekBySub[subs[i]['id']]! > 0) Expanded(flex: weekBySub[subs[i]['id']]!, child: Container(height: 12, color: subjectColor(i))),
              ]),
            ),
          ),
        for (var i = 0; i < subs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Container(width: 9, height: 9, decoration: BoxDecoration(color: subjectColor(i), borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 8),
              Expanded(child: Text('${subs[i]['name']}', style: ts(13), overflow: TextOverflow.ellipsis)),
              Text('aaj ${fmtMin(subjMinutes(todayKey, subs[i]['id']))} · hafta ${fmtMin(weekBySub[subs[i]['id']]!)}  ', style: ts(11, c: P.muted)),
              SmallChip('−', onTap: () => addSubjMinutes(todayKey, subs[i]['id'], -15)),
              const SizedBox(width: 4),
              SmallChip('+15', onTap: () => addSubjMinutes(todayKey, subs[i]['id'], 15), bg: subjectColor(i).withValues(alpha: .25)),
            ]),
          ),
      ]),
    );
  }

  Widget _sleep() {
    final l = logOf(todayKey);
    final sleep = ((l['sleep'] ?? 0) as num).toInt();
    final breaks = ((l['breaks'] ?? 0) as num).toInt();
    final longest = ((l['longest'] ?? 0) as num).toInt();
    final last7 = List.generate(7, (i) => ((logOf(dkey(today().subtract(Duration(days: 6 - i))))['sleep'] ?? 0) as num).toDouble());
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('😴 Sleep & breaks · aaj'),
        _logRow('Neend (raat)', fmtMin(sleep), () => setLog(todayKey, 'sleep', max(0, sleep - 30)), () => setLog(todayKey, 'sleep', sleep + 30),
            sleep > 0 && sleep < 360 ? cRed : null),
        _logRow('Breaks liye', '$breaks', () => setLog(todayKey, 'breaks', max(0, breaks - 1)), () => setLog(todayKey, 'breaks', breaks + 1)),
        _logRow('Sabse lamba baithna', fmtMin(longest), () => setLog(todayKey, 'longest', max(0, longest - 15)), () => setLog(todayKey, 'longest', longest + 15),
            longest > 120 ? cRed : null),
        const SizedBox(height: 8),
        Text('Pichle 7 din ki neend', style: ts(11, c: P.muted)),
        const SizedBox(height: 6),
        BarChart([
          for (var i = 0; i < 7; i++)
            BarDatum(daysShort[today().subtract(Duration(days: 6 - i)).weekday - 1][0], last7[i] / 60, last7[i] > 0 && last7[i] < 360 ? cRed : cViolet),
        ], height: 90, maxValue: 10, targetLine: 7, targetLabel: '7h'),
      ]),
    );
  }

  Widget _logRow(String label, String v, VoidCallback minus, VoidCallback plus, [Color? warn]) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: Text(label, style: ts(13))),
          Text(v, style: ts(15, w: FontWeight.w800, c: warn)),
          const SizedBox(width: 10),
          SmallChip('−', onTap: minus),
          const SizedBox(width: 4),
          SmallChip('+', onTap: plus, bg: P.accent.withValues(alpha: .2)),
        ]),
      );

  Widget _weeksFeed() {
    final mon = mondayOf(today());
    final weeks = List.generate(6, (i) => mon.subtract(Duration(days: 7 * i)));
    final target = dailyTarget * 7;
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('Weekly hours'),
        for (var i = 0; i < weeks.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              SizedBox(width: 92, child: Text(i == 0 ? 'Is hafte' : (i == 1 ? 'Pichla hafta' : fmtDate(weeks[i])), style: ts(12, c: P.muted))),
              Expanded(child: Track(weekMinutes(weeks[i]) / max(1, target), weekMinutes(weeks[i]) >= target ? cGreen : P.accent)),
              SizedBox(width: 54, child: Text(fmtHours(weekMinutes(weeks[i])), textAlign: TextAlign.right, style: ts(12.5, w: FontWeight.w700))),
            ]),
          ),
      ]),
    );
  }

  Widget _badges() => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H3('🏅 Badges'),
          LayoutBuilder(builder: (c, box) {
            final cols = box.maxWidth > 900 ? 4 : (box.maxWidth > 500 ? 2 : 1);
            final w = (box.maxWidth - (cols - 1) * 10) / cols;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final b in badgeList())
                SizedBox(
                  width: w,
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        color: P.input, borderRadius: BorderRadius.circular(12), border: Border.all(color: badgeUnlocked(b['id']) ? cAmber.withValues(alpha: .6) : P.border)),
                    child: Row(children: [
                      Opacity(opacity: badgeUnlocked(b['id']) ? 1 : .35, child: Text('${b['emoji']}', style: const TextStyle(fontSize: 26))),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${b['name']}', style: ts(12.5, w: FontWeight.w700)),
                          Text(badgeDesc(b), style: ts(10.5, c: P.muted)),
                          const SizedBox(height: 5),
                          Track(badgeProgress(b).$1, badgeUnlocked(b['id']) ? cAmber : P.accent, height: 4),
                          const SizedBox(height: 3),
                          Text(badgeProgress(b).$2, style: ts(10, c: P.muted)),
                        ]),
                      ),
                    ]),
                  ),
                ),
            ]);
          }),
        ]),
      );
}
