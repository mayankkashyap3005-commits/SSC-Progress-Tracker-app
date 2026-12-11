import 'dart:math';

import '../data/store.dart';
import 'rules.dart';

/// Pretty-progress style widget designs (collection 'pwidgets').
/// Fields: title, type, style (dots|bars|squares|ring), bg, fg, txt (ARGB ints), alpha (0-100),
/// startDate/endDate (for type 'date'), subjectId (for type 'subject'), order.
const pwTypes = ['exam', 'date', 'year', 'month', 'syllabus', 'subject', 'today', 'targets', 'week'];
const pwTypeNames = {
  'exam': '⏳ Exam countdown',
  'date': '📅 Kisi date tak',
  'year': '🗓️ Saal ka progress',
  'month': '📆 Mahine ka progress',
  'syllabus': '📚 Pura syllabus',
  'subject': '📖 Ek subject',
  'today': '⏱️ Aaj ki padhai',
  'targets': '✅ Aaj ke targets',
  'week': '🔥 Is hafte padhai wale din',
};
const pwStyles = ['dots', 'bars', 'squares', 'ring'];
const pwStyleNames = ['Dots', 'Bars', 'Squares', 'Ring'];

const pwBgChoices = [0xFF2B3A4A, 0xFF17171D, 0xFF000000, 0xFFFFFFFF, 0xFF0E1C33, 0xFF3B1A6E, 0xFF13281E, 0xFF5B2333, 0xFFF3E9DC, 0xFFFFE4EC];
const pwFgChoices = [0xFFFFD54F, 0xFFFFFFFF, 0xFF338CED, 0xFF34D399, 0xFFE8618C, 0xFFFF8A4C, 0xFF9887EF, 0xFF22D3EE, 0xFF111111, 0xFFEB6263];

List<Doc> pwidgets() => store.sorted('pwidgets');

/// Puts three ready-made widgets in place the first time (fixed ids, so two phones don't make copies).
void seedPWidgets() {
  final raw = store.raw()['pwidgets']!;
  if (raw.isNotEmpty) return;
  final defs = <String, Doc>{
    'pw_exam': {'title': 'SSSC Exam', 'type': 'exam', 'style': 'dots', 'bg': 0xFF2B3A4A, 'fg': 0xFFFFD54F, 'txt': 0xFFFFFFFF, 'alpha': 100, 'order': 0, 'startDate': todayKey},
    'pw_syl': {'title': 'Syllabus', 'type': 'syllabus', 'style': 'bars', 'bg': 0xFF17171D, 'fg': 0xFF34D399, 'txt': 0xFFFFFFFF, 'alpha': 95, 'order': 1},
    'pw_today': {'title': 'Aaj ki padhai', 'type': 'today', 'style': 'ring', 'bg': 0xFF0E1C33, 'fg': 0xFF338CED, 'txt': 0xFFFFFFFF, 'alpha': 95, 'order': 2},
  };
  defs.forEach((id, d) => store.put('pwidgets', id, {...d, '_u': 1}, fromRemote: true));
}

class PwData {
  final String title, label, style;
  final int filled, total, bg, fg, txt, alpha;
  final DateTime? start, end;
  const PwData(this.title, this.label, this.style, this.filled, this.total, this.bg, this.fg, this.txt, this.alpha, this.start, this.end);
  double get pct => total <= 0 ? 0 : filled / total;

  /// What the phone widget reads (colours as RGB so they fit an int on Android).
  Map<String, dynamic> toJson() => {
        'title': title,
        'style': style,
        'bg': bg & 0xFFFFFF,
        'fg': fg & 0xFFFFFF,
        'txt': txt & 0xFFFFFF,
        'alpha': alpha,
        if (start != null && end != null) ...{'startMs': start!.millisecondsSinceEpoch, 'endMs': end!.millisecondsSinceEpoch}
        else ...{'filled': filled, 'total': total, 'label': label},
      };
}

String _leftLabel(int left) => left > 1 ? '$left din bache' : (left == 1 ? 'Kal hai!' : (left == 0 ? 'Aaj hai! 💪' : 'Ho gaya ✓'));

PwData resolvePW(Doc d) {
  final type = '${d['type'] ?? 'exam'}';
  final style = pwStyles.contains(d['style']) ? '${d['style']}' : 'dots';
  final bg = ((d['bg'] ?? 0xFF2B3A4A) as num).toInt();
  final fg = ((d['fg'] ?? 0xFFFFD54F) as num).toInt();
  final txt = ((d['txt'] ?? 0xFFFFFFFF) as num).toInt();
  final alpha = (((d['alpha'] ?? 100) as num) * 2.55).round().clamp(0, 255);
  var title = '${d['title'] ?? ''}';
  final t = today();

  PwData dates(DateTime s, DateTime e) {
    final total = max(1, daysBetween(s, e));
    final filled = daysBetween(s, t).clamp(0, total);
    return PwData(title, _leftLabel(daysBetween(t, e)), style, filled, total, bg, fg, txt, alpha, s, e);
  }

  PwData count(int filled, int total, String label) => PwData(title, label, style, min(filled, max(total, 1)), max(total, 1), bg, fg, txt, alpha, null, null);

  switch (type) {
    case 'exam':
      final e = examDate();
      final s = parseDate(d['startDate']) ?? e.subtract(const Duration(days: 180));
      return dates(s.isBefore(e) ? s : e.subtract(const Duration(days: 30)), e);
    case 'date':
      final e = parseDate(d['endDate']) ?? t.add(const Duration(days: 30));
      final s = parseDate(d['startDate']) ?? t;
      return dates(s.isBefore(e) ? s : e.subtract(const Duration(days: 1)), e);
    case 'year':
      return dates(DateTime(t.year), DateTime(t.year + 1));
    case 'month':
      return dates(DateTime(t.year, t.month), DateTime(t.year, t.month + 1));
    case 'syllabus':
    case 'subject':
      final sid = type == 'subject' ? '${d['subjectId'] ?? ''}' : null;
      final chs = store.all('chapters', (c) => sid == null || c['subjectId'] == sid);
      final done = chs.where((c) => chapterStatus(c) == 'done').length;
      return count(done, chs.length, '$done/${chs.length} chapters');
    case 'today':
      final m = minutesOn(todayKey);
      final tgt = max(15, dailyTarget.toInt());
      return count((m / 15).floor(), (tgt / 15).ceil(), '${fmtMin(m)} / ${fmtHours(tgt)}');
    case 'targets':
      final l = targetsOn(todayKey);
      final dn = l.where((x) => x['done'] == true).length;
      return count(dn, max(1, l.length), '$dn/${l.length} done');
    case 'week':
      final mon = t.subtract(Duration(days: t.weekday - 1));
      var n = 0;
      for (var i = 0; i < 7; i++) {
        if (dayCounts(dkey(mon.add(Duration(days: i))))) n++;
      }
      return count(n, 7, '$n/7 din');
  }
  return count(0, 1, '');
}
