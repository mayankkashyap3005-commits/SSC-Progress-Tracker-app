import 'dart:math';

import '../data/store.dart';

// ---------------- dates ----------------
String dkey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String get todayKey => dkey(today());
String get tomorrowKey => dkey(today().add(const Duration(days: 1)));
String get yesterdayKey => dkey(today().subtract(const Duration(days: 1)));
DateTime? parseDate(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;

const monthsShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const daysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String fmtDate(DateTime d) => '${d.day} ${monthsShort[d.month - 1]}';
String fmtDateLong(DateTime d) => '${d.day} ${monthsShort[d.month - 1]} ${d.year}';
String fmtMin(num m) {
  final h = m ~/ 60, r = (m % 60).round();
  if (h == 0) return '${r}m';
  return r == 0 ? '${h}h' : '${h}h ${r.toString().padLeft(2, '0')}m';
}

String fmtHours(num m) {
  final h = m / 60;
  return h == h.roundToDouble() ? '${h.round()}h' : '${h.toStringAsFixed(1)}h';
}

int daysBetween(DateTime a, DateTime b) => DateTime(b.year, b.month, b.day).difference(DateTime(a.year, a.month, a.day)).inDays;

// ---------------- subjects / chapters / topics ----------------
List<Doc> subjects() => store.sorted('subjects');
List<Doc> chaptersOf(String subjectId) => store.sorted('chapters', (c) => c['subjectId'] == subjectId);
List<Doc> topicsOf(String chapterId) => store.sorted('topics', (t) => t['chapterId'] == chapterId);

/// ns / ip / done. Manual status (from Kanban drag) wins.
String chapterStatus(Doc ch) {
  if (ch['statusManual'] == true && ch['status'] is String) return ch['status'];
  final t = topicsOf(ch['id']);
  if (t.isEmpty) return (ch['status'] as String?) ?? 'ns';
  final d = t.where((x) => x['done'] == true).length;
  if (d == 0) return 'ns';
  if (d == t.length) return 'done';
  return 'ip';
}

/// Returns (done, total) topics for a subject; chapters without topics count as 1 unit.
(int, int) subjectUnits(String subjectId) {
  var done = 0, total = 0;
  for (final ch in chaptersOf(subjectId)) {
    final t = topicsOf(ch['id']);
    if (t.isEmpty) {
      total += 1;
      if (chapterStatus(ch) == 'done') done += 1;
    } else {
      total += t.length;
      done += t.where((x) => x['done'] == true).length;
    }
  }
  return (done, total);
}

(int, int) overallUnits() {
  var d = 0, t = 0;
  for (final s in subjects()) {
    final (a, b) = subjectUnits(s['id']);
    d += a;
    t += b;
  }
  return (d, t);
}

/// counts of chapters by status for one subject (or all when null)
Map<String, int> chapterCounts([String? subjectId]) {
  final m = {'done': 0, 'ip': 0, 'ns': 0};
  final chs = store.all('chapters', (c) => subjectId == null || c['subjectId'] == subjectId);
  for (final c in chs) {
    m[chapterStatus(c)] = m[chapterStatus(c)]! + 1;
  }
  return m;
}

double? practiceAccuracy(Doc ch) {
  final a = (ch['pAttempt'] ?? 0) as num;
  if (a <= 0) return null;
  return ((ch['pCorrect'] ?? 0) as num) / a;
}

String suggestedLevel(double acc) => acc < .55 ? 'weak' : (acc <= .75 ? 'medium' : 'good');

// ---------------- revision ----------------
class RevDue {
  final Doc chapter;
  final Doc? subject;
  final int overdueDays; // >0 overdue, 0 today, -1 tomorrow
  final int sinceDays;
  final int stage; // 1-based revision number that is due
  RevDue(this.chapter, this.subject, this.overdueDays, this.sinceDays, this.stage);
}

DateTime? lastRevisedOrDone(Doc ch) => parseDate(ch['lastRevised']) ?? parseDate(ch['doneAt']);

List<int> parseIntervals(dynamic v) {
  final l = (v is List ? v : '$v'.split(RegExp(r'[,\s]+')))
      .map((e) => int.tryParse('$e'.trim()))
      .whereType<int>()
      .where((e) => e > 0)
      .toList()
    ..sort();
  return l;
}

/// Days after a chapter is done when revisions are due (default 5, 11, 21).
/// A subject can have its own list.
List<int> revIntervals([String? subjectId]) {
  final sub = subjectId == null ? null : store.get('subjects', subjectId);
  final own = parseIntervals(sub?['revIntervals'] ?? '');
  if (own.isNotEmpty) return own;
  final g = parseIntervals(store.settings['revIntervals'] ?? '');
  return g.isNotEmpty ? g : const [5, 11, 21];
}

/// Next revision due date for a done chapter, or null.
DateTime? nextRevisionDate(Doc ch) {
  if (chapterStatus(ch) != 'done') return null;
  final manual = parseDate(ch['nextRev']);
  if (manual != null) return DateTime(manual.year, manual.month, manual.day);
  final done = parseDate(ch['doneAt']) ?? parseDate(ch['lastRevised']);
  if (done == null) return null;
  final ints = revIntervals(ch['subjectId'] as String?);
  final rc = ((ch['revCount'] ?? 0) as num).toInt();
  final d0 = DateTime(done.year, done.month, done.day);
  if (rc < ints.length) return d0.add(Duration(days: ints[rc]));
  // all planned revisions done: keep repeating with the last gap
  final gap = ints.length > 1 ? ints.last - ints[ints.length - 2] : ints.last;
  final last = parseDate(ch['lastRevised']) ?? d0;
  return DateTime(last.year, last.month, last.day).add(Duration(days: max(1, gap)));
}

List<RevDue> revisionDue({bool includeTomorrow = true, DateTime? on}) {
  final out = <RevDue>[];
  final t = on ?? today();
  for (final ch in store.all('chapters')) {
    final due = nextRevisionDate(ch);
    if (due == null) continue;
    final od = daysBetween(due, t);
    if (od >= 0 || (includeTomorrow && od == -1)) {
      final base = lastRevisedOrDone(ch) ?? due;
      out.add(RevDue(ch, store.get('subjects', ch['subjectId'] ?? ''), od, daysBetween(base, t), ((ch['revCount'] ?? 0) as num).toInt() + 1));
    }
  }
  out.sort((a, b) => b.overdueDays.compareTo(a.overdueDays));
  return out;
}

void markRevised(String chapterId) {
  final ch = store.get('chapters', chapterId);
  if (ch == null) return;
  store.update('chapters', chapterId, {
    'lastRevised': DateTime.now().toIso8601String(),
    'revCount': ((ch['revCount'] ?? 0) as num).toInt() + 1,
    'nextRev': null,
  });
  // tick today's auto revision target too
  final tid = 'rev_${todayKey}_$chapterId';
  if (store.get('targets', tid) != null) store.update('targets', tid, {'done': true});
}

/// Adds a "Revision: ..." target for today for every chapter whose revision is due.
/// Uses a fixed id so a target the user deleted is not added again.
void autoRevisionTargets() {
  final raw = store.raw()['targets']!;
  for (final r in revisionDue(includeTomorrow: false)) {
    final id = 'rev_${todayKey}_${r.chapter['id']}';
    if (raw.containsKey(id)) continue;
    store.put('targets', id, {
      'date': todayKey,
      'title': 'Revision ${r.stage}: ${r.chapter['name']}${r.subject == null ? '' : ' (${r.subject!['name']})'}',
      'chapterId': r.chapter['id'],
      'kind': 'revision',
      'minutes': 30,
      'done': false,
      'auto': true,
    });
  }
}

/// Tick / untick a target. Ticking a revision target counts as a revision.
void toggleTarget(String id) {
  final t = store.get('targets', id);
  if (t == null) return;
  final nowDone = t['done'] != true;
  store.update('targets', id, {'done': nowDone});
  final chId = t['chapterId'];
  if (nowDone && t['kind'] == 'revision' && chId is String) {
    final ch = store.get('chapters', chId);
    final lr = parseDate(ch?['lastRevised']);
    if (ch != null && (lr == null || dkey(lr) != todayKey)) markRevised(chId);
  }
}

// ---------------- exam / syllabus vs time ----------------
DateTime examDate() => parseDate(store.settings['examDate']) ?? today().add(const Duration(days: 95));
int daysLeft() => max(0, daysBetween(today(), examDate()));

class SyllabusPace {
  final int remaining, studyDays, doneThisWeek, neededThisWeek;
  final double perDay;
  bool get onTrack => doneThisWeek >= neededThisWeek;
  SyllabusPace(this.remaining, this.studyDays, this.perDay, this.doneThisWeek, this.neededThisWeek);
}

SyllabusPace syllabusPace() {
  final chs = store.all('chapters');
  final remaining = chs.where((c) => chapterStatus(c) != 'done').length;
  final studyDays = max(1, daysLeft() - 30);
  final perDay = remaining / studyDays;
  final weekStart = today().subtract(Duration(days: today().weekday - 1));
  final doneWeek = chs.where((c) {
    final d = parseDate(c['doneAt']);
    return chapterStatus(c) == 'done' && d != null && !d.isBefore(weekStart);
  }).length;
  final needed = (perDay * 7).ceil();
  return SyllabusPace(remaining, studyDays, perDay, doneWeek, needed);
}

// ---------------- study logs ----------------
Doc logOf(String key) => store.get('logs', key) ?? {};
int minutesOn(String key) => ((logOf(key)['minutes'] ?? 0) as num).toInt();
int get dailyTarget => store.s<num>('dailyTarget', 240).toInt();

void addMinutes(String key, int delta) {
  final cur = minutesOn(key);
  store.put('logs', key, {...logOf(key), 'minutes': max(0, cur + delta)});
}

void setLog(String key, String field, num value) => store.put('logs', key, {...logOf(key), field: value});

/// A day counts for the streak if half the daily target was studied, or the user tapped the streak (check-in).
bool dayCounts(String key) => logOf(key)['checkin'] == true || (minutesOn(key) >= dailyTarget / 2 && minutesOn(key) > 0);
bool checkedInToday() => dayCounts(todayKey);

/// Tap on streak: count today. Returns true if it was newly counted.
bool checkInToday() {
  if (dayCounts(todayKey)) return false;
  store.put('logs', todayKey, {...logOf(todayKey), 'checkin': true});
  return true;
}

int streak() {
  var n = 0;
  var d = today();
  // today counts only if already met, otherwise start from yesterday
  if (!dayCounts(dkey(d))) d = d.subtract(const Duration(days: 1));
  while (dayCounts(dkey(d))) {
    n++;
    d = d.subtract(const Duration(days: 1));
  }
  return n;
}

List<(DateTime, int)> lastDays(int n) =>
    List.generate(n, (i) {
      final d = today().subtract(Duration(days: n - 1 - i));
      return (d, minutesOn(dkey(d)));
    });

int weekMinutes(DateTime monday) =>
    List.generate(7, (i) => minutesOn(dkey(monday.add(Duration(days: i))))).fold(0, (a, b) => a + b);

DateTime mondayOf(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

String? burnoutAlert() {
  final t = today();
  var lowSleep = 0;
  for (var i = 0; i < 3; i++) {
    final s = ((logOf(dkey(t.subtract(Duration(days: i))))['sleep'] ?? 0) as num);
    if (s > 0 && s < 360) lowSleep++;
  }
  final l = logOf(todayKey);
  final longest = ((l['longest'] ?? 0) as num);
  final breaks = ((l['breaks'] ?? 0) as num);
  final mins = minutesOn(todayKey);
  final fewBreaks = mins >= 120 && breaks < mins / 120;
  if (lowSleep >= 3 || longest > 120 || fewBreaks) {
    final parts = <String>[];
    if (lowSleep >= 3) parts.add('3 din se neend 6h se kam');
    if (longest > 120) parts.add('${fmtMin(longest)} bina break ke baithe');
    if (fewBreaks) parts.add('breaks kam');
    return 'Burnout alert: ${parts.join(', ')}. Aaj 7h so jao, har 50 min pe 10 min break lo.';
  }
  return null;
}

// ---------------- mocks ----------------
List<Doc> cutoffs() {
  final l = store.all('cutoffs');
  l.sort((a, b) => ((a['min'] ?? 0) as num).compareTo((b['min'] ?? 0) as num));
  return l;
}

Doc? levelFor(num score) {
  Doc? best;
  for (final c in cutoffs()) {
    if (score >= ((c['min'] ?? 0) as num)) best = c;
  }
  return best ?? (cutoffs().isNotEmpty ? cutoffs().first : null);
}

int levelIndex(num score) {
  final l = cutoffs();
  var idx = 0;
  for (var i = 0; i < l.length; i++) {
    if (score >= ((l[i]['min'] ?? 0) as num)) idx = i;
  }
  return idx;
}

Doc? nextLevel(num score) {
  for (final c in cutoffs()) {
    if (((c['min'] ?? 0) as num) > score) return c;
  }
  return null;
}

List<Doc> mocks({String? type}) {
  final l = store.all('mocks', (m) => type == null || m['type'] == type);
  l.sort((a, b) => (a['date'] ?? '').toString().compareTo((b['date'] ?? '').toString()));
  return l;
}

const sectionNames = ['General Awareness', 'Reasoning', 'Quant', 'English'];

String? weakSection() {
  final last = mocks(type: 'mock').reversed.take(3).toList();
  if (last.isEmpty) return null;
  String? worst;
  var worstPct = 2.0;
  for (final s in sectionNames) {
    var sum = 0.0, n = 0;
    for (final m in last) {
      final sec = (m['sections'] as Map?)?[s];
      if (sec is Map && ((sec['max'] ?? 0) as num) > 0) {
        sum += ((sec['marks'] ?? 0) as num) / (sec['max'] as num);
        n++;
      }
    }
    if (n > 0 && sum / n < worstPct) {
      worstPct = sum / n;
      worst = s;
    }
  }
  return worst;
}

double weakSectionAvg(String section) {
  final last = mocks(type: 'mock').reversed.take(3).toList();
  var sum = 0.0, n = 0;
  for (final m in last) {
    final sec = (m['sections'] as Map?)?[section];
    if (sec is Map) {
      sum += ((sec['marks'] ?? 0) as num).toDouble();
      n++;
    }
  }
  return n == 0 ? 0 : sum / n;
}

// ---------------- badges ----------------
/// Badge kinds the user can pick when making a badge.
const badgeKinds = {
  'streak': 'Streak (din lagatar)',
  'goaldays': 'Din lagatar daily target poora',
  'hours': 'Total padhai (ghante)',
  'chapters': 'Chapters done',
  'mocks': 'Mock tests diye',
  'score': 'Mock score (kam se kam)',
  'revisions': 'Total revisions',
};


List<Doc> badgeList() => store.sorted('badgedefs');

String badgeDesc(Doc b) {
  final v = b['value'];
  switch (b['kind']) {
    case 'streak':
      return '$v din lagatar padhai';
    case 'goaldays':
      return '$v din lagatar daily target';
    case 'hours':
      return '$v ghante padhai';
    case 'chapters':
      return '$v chapters done';
    case 'mocks':
      return '$v mock tests';
    case 'score':
      return 'Mock mein $v+ marks';
    case 'revisions':
      return '$v revisions';
  }
  return '';
}

int _bestGoalRun() {
  var run = 0, best = 0;
  for (final (_, m) in lastDays(120)) {
    run = m >= dailyTarget && m > 0 ? run + 1 : 0;
    best = max(best, run);
  }
  return best;
}

/// (progress 0..1, label)
(double, String) badgeProgress(Doc b) {
  final v = max(1, ((b['value'] ?? 1) as num).toInt());
  switch (b['kind']) {
    case 'streak':
      return (min(1, streak() / v), '${streak()} / $v');
    case 'goaldays':
      final r = _bestGoalRun();
      return (min(1, r / v), '${min(r, v)} / $v');
    case 'hours':
      final h = store.all('logs').fold<num>(0, (a, l) => a + ((l['minutes'] ?? 0) as num)) / 60;
      return (min(1, h / v), '${h.round()} / ${v}h');
    case 'chapters':
      final n = chapterCounts()['done']!;
      return (min(1, n / v), '$n / $v');
    case 'mocks':
      final n = mocks(type: 'mock').length;
      return (min(1, n / v), '$n / $v');
    case 'score':
      final ok = mocks().any((m) => ((m['score'] ?? 0) as num) >= v);
      return (ok ? 1 : 0, ok ? 'Unlocked' : '$v+ chahiye');
    case 'revisions':
      final n = store.all('chapters').fold<num>(0, (a, c) => a + ((c['revCount'] ?? 0) as num)).toInt();
      return (min(1, n / v), '$n / $v');
  }
  return (0, '');
}

/// Unlock any newly achieved badges. Returns the new ones.
List<Doc> checkBadges() {
  final newOnes = <Doc>[];
  for (final b in badgeList()) {
    if (store.get('badges', b['id']) != null) continue;
    if (badgeProgress(b).$1 >= 1) {
      store.put('badges', b['id'], {'at': DateTime.now().toIso8601String()});
      newOnes.add(b);
    }
  }
  return newOnes;
}

bool badgeUnlocked(String id) => store.get('badges', id) != null;

// ---------------- weekly report ----------------
class WeekReport {
  final DateTime monday;
  final int minutes, prevMinutes, chapters, prevChapters, revisions;
  final num? bestMock, prevBestMock;
  final String bestDay, weak;
  final int bestDayMin;
  WeekReport(this.monday, this.minutes, this.prevMinutes, this.chapters, this.prevChapters, this.revisions, this.bestMock,
      this.prevBestMock, this.bestDay, this.bestDayMin, this.weak);
}

WeekReport weekReport(DateTime monday) {
  final prev = monday.subtract(const Duration(days: 7));
  final end = monday.add(const Duration(days: 7));
  bool inW(DateTime? d, DateTime s) => d != null && !d.isBefore(s) && d.isBefore(s.add(const Duration(days: 7)));
  final chs = store.all('chapters');
  int doneIn(DateTime s) => chs.where((c) => inW(parseDate(c['doneAt']), s)).length;
  num? bestIn(DateTime s) {
    final l = mocks(type: 'mock').where((m) => inW(parseDate(m['date']), s)).map((m) => (m['score'] ?? 0) as num);
    return l.isEmpty ? null : l.reduce(max);
  }

  var bestDay = '-', bestMin = 0;
  for (var i = 0; i < 7; i++) {
    final m = minutesOn(dkey(monday.add(Duration(days: i))));
    if (m > bestMin) {
      bestMin = m;
      bestDay = daysShort[i];
    }
  }
  final revs = chs.where((c) {
    final d = parseDate(c['lastRevised']);
    return d != null && !d.isBefore(monday) && d.isBefore(end);
  }).length;
  return WeekReport(monday, weekMinutes(monday), weekMinutes(prev), doneIn(monday), doneIn(prev), revs, bestIn(monday), bestIn(prev),
      bestDay, bestMin, weakSection() ?? '-');
}

// ---------------- quotes ----------------
const quotes = [
  'Mehnat itni khamoshi se karo ki result shor macha de.',
  'Aaj ka dard kal ki taaqat banega.',
  'Sapne woh nahi jo neend mein aaye, sapne woh hain jo neend na aane de.',
  'Jo roz thoda padhta hai, wahi exam ke din aage hota hai.',
  'Har din ek chapter, har hafte ek jeet.',
  'Mushkil waqt kaam ka nahi, kaam karne walon ka hota hai.',
  'Consistency hi asli talent hai.',
  'Ek ghanta aaj, ek seat kal.',
  'Haar tab hoti hai jab maan lete hain, jeet tab jab thaan lete hain.',
  'Selection list mein naam chahiye toh aaj phone side mein rakho.',
  'Dheere chalo par ruko mat.',
  'Kal ka topper aaj ki mehnat se banta hai.',
  'Revision hi asli padhai hai.',
  'Galtiyan likho, dobara mat karo.',
  'Padhai ka koi shortcut nahi, bas daily routine hai.',
  'Jab thak jao toh yaad karo shuru kyun kiya tha.',
  'Thoda thoda roz, bahut bada result.',
  'Mock mein gire toh seekho, exam mein uth jaoge.',
  'Aaj ka target poora, kal ki tension aadhi.',
  'Tum jitna sochte ho usse zyada kar sakte ho.',
  'Success ek din mein nahi milti, par ek din zaroor milti hai.',
  'Focus rakho, result apne aap aayega.',
  'Jo samay ki kadar karta hai, samay uski kadar karta hai.',
  'Neend poori, dimaag tez.',
  'Har sawal ek mauka hai seekhne ka.',
  'Khud se compete karo, kal se behtar bano.',
  'Bahane nahi, bas ek aur chapter.',
  'Mehnat ka phal meetha hota hai, bas thoda der se milta hai.',
  'Exam hall mein wahi jeetega jo aaj ghar pe jeeta.',
  'Discipline motivation se zyada door tak le jaata hai.',
];

String quoteOfDay() {
  final d = today();
  final doy = daysBetween(DateTime(d.year, 1, 1), d);
  return quotes[doy % quotes.length];
}

// ---------------- targets ----------------
List<Doc> targetsOn(String key) {
  final l = store.all('targets', (t) => t['date'] == key);
  l.sort((a, b) => (a['time'] ?? '99').toString().compareTo((b['time'] ?? '99').toString()));
  return l;
}

void addTarget(String date, String title, {String? chapterId, String kind = 'study', String? time, int minutes = 30, String? carried}) {
  store.add('targets', {
    'date': date,
    'title': title,
    'chapterId': chapterId,
    'kind': kind,
    'time': time,
    'minutes': minutes,
    'done': false,
    'carried': carried,
  });
}
