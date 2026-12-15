import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../celebrate.dart';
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
  int range = 1; // 0 7d, 1 30d, 2 90d, 3 180d, 4 365d
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && store.settings['timerStart'] != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final t = minutesOn(todayKey), y = minutesOn(yesterdayKey);
    final diff = t - y;
    final burn = burnoutAlert();
    return PageBody([
      PageHeader('⏱️ Focus Log', subtitle: 'Roz kitna padha, kal se compare', actions: [
        GestureDetector(onTap: () => tapStreak(context), child: StatChip('🔥 ${streak()} din streak${checkedInToday() ? ' ✓' : ''}')),
        Btn('🛣️ Road', small: true, ghost: true, onTap: () => Shell.of(context)?.go(9)),
      ]),
      if (burn != null) Alert('🧠 $burn', color: cRed),
      RGrid([
        _addCard(t, y, diff),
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
      ], flex: const [3, 2]),
      _stock(),
      RGrid([_heatmap(), _subjectSplit()]),
      RGrid([_sleep(), _weeksFeed()]),
      _badges(),
    ]);
  }

  Widget _addCard(int t, int y, int diff) {
    final ts0 = parseDate(store.settings['timerStart']);
    final running = ts0 != null;
    final el = running ? DateTime.now().difference(ts0) : Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('Aaj ki padhai'),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(fmtMin(t), style: ts(32, w: FontWeight.w800, c: P.accent)),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(diff == 0 ? 'kal jitna' : (diff > 0 ? '▲ kal se ${fmtMin(diff)} zyada' : '▼ kal se ${fmtMin(-diff)} kam'),
                style: ts(12.5, w: FontWeight.w700, c: diff >= 0 ? cGreen : cRed)),
          ),
        ]),
        Text('Kal: ${fmtMin(y)}', style: ts(11.5, c: P.muted)),
        const SizedBox(height: 12),
        if (running)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: cGreen.withValues(alpha: .12), borderRadius: BorderRadius.circular(12), border: Border.all(color: cGreen.withValues(alpha: .4))),
            child: Row(children: [
              Text('⏱️ ${two(el.inHours)}:${two(el.inMinutes % 60)}:${two(el.inSeconds % 60)}', style: ts(20, w: FontWeight.w800, c: cGreen)),
              const Spacer(),
              Btn('■ Stop & save', color: cRed, onTap: () => stopTimer(context)),
            ]),
          )
        else
          Row(children: [
            Expanded(child: Btn('▶ Timer start', color: cGreen, expand: true, onTap: () => store.setSetting('timerStart', DateTime.now().toIso8601String()))),
            const SizedBox(width: 8),
            Expanded(child: Btn('+ Time add karo', expand: true, onTap: () => addTimeDialog(context))),
          ]),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final m in [15, 30, 60, 120]) SmallChip('+${fmtMin(m)}', onTap: () => addMinutes(todayKey, m), bg: P.accent.withValues(alpha: .2)),
          SmallChip('−15m', onTap: () => addMinutes(todayKey, -15)),
        ]),
      ]),
    );
  }

  Widget _stock() {
    const days = [7, 30, 90, 180, 365];
    final n = days[range];
    final l = lastDays(n);
    final vals = [for (final e in l) e.$2 / 60.0];
    final total = l.fold<int>(0, (a, e) => a + e.$2);
    final studied = l.where((e) => e.$2 > 0).length;
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        H3('📈 Padhai ka graph', trailing: Text('${fmtHours(total)} · avg ${fmtMin(studied == 0 ? 0 : total ~/ studied)}/din', style: ts(12, c: P.muted))),
        Seg(const ['7D', '1M', '3M', '6M', '1Y'], range, (i) => setState(() => range = i)),
        const SizedBox(height: 12),
        StockChart(vals, [for (final e in l) fmtDate(e.$1)], target: dailyTarget / 60, color: total == 0 ? P.muted : (vals.last >= dailyTarget / 60 ? cGreen : P.accent)),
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


void stopTimer(BuildContext context) {
  final st = parseDate(store.settings['timerStart']);
  store.setSetting('timerStart', null);
  if (st == null) return;
  final m = DateTime.now().difference(st).inMinutes;
  if (m <= 0) return;
  final sid = store.settings['timerSubject'];
  if (sid is String && store.get('subjects', sid) != null) {
    addSubjMinutes(dkey(st), sid, m);
  } else {
    addMinutes(dkey(st), m);
  }
  toast(context, '${fmtMin(m)} add ho gaya ✅');
}

/// Easy way to add study time: day, subject, hours + minutes.
Future<void> addTimeDialog(BuildContext context) async {
  var day = 0, h = 1, m = 0, mode = 0;
  String? sid;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text('Padhai ka time', style: ts(16, w: FontWeight.w700)),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Seg(const ['Aaj', 'Kal'], day, (i) => set(() => day = i)),
            const SizedBox(height: 10),
            Seg(const ['Jodo (+)', 'Total set karo'], mode, (i) => set(() => mode = i)),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              StepperBox('${h}h', () => set(() => h = max(0, h - 1)), () => set(() => h = min(16, h + 1))),
              const SizedBox(width: 14),
              StepperBox('${m}m', () => set(() => m = (m - 15) % 60), () => set(() => m = (m + 15) % 60)),
            ]),
            const SizedBox(height: 14),
            DropdownButtonFormField<String?>(
              initialValue: sid,
              decoration: const InputDecoration(hintText: 'Subject (optional)'),
              items: [
                const DropdownMenuItem(value: null, child: Text('— Koi bhi subject —')),
                for (final s in subjects()) DropdownMenuItem(value: s['id'] as String, child: Text('${s['name']}')),
              ],
              onChanged: (v) => set(() => sid = v),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  final key = day == 0 ? todayKey : yesterdayKey;
  final total = h * 60 + m;
  final delta = mode == 0 ? total : total - minutesOn(key);
  if (sid != null) {
    addSubjMinutes(key, sid!, delta);
  } else {
    addMinutes(key, delta);
  }
  if (context.mounted) toast(context, mode == 0 ? '${fmtMin(total)} jud gaya ✅' : '${day == 0 ? 'Aaj' : 'Kal'} ka total ${fmtMin(total)} ✅');
}
