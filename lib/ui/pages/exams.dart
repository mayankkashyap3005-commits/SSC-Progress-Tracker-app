import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../logic/rules.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Exam forms: which exam was filled when, fee, last form date, exam date.
/// Collection 'exams': {name, appliedOn, fee, lastDate, examDate, status, notes, order}
const examStatuses = ['todo', 'filled', 'admit', 'given', 'result'];
const examStatusNames = {'todo': 'Bharna hai', 'filled': 'Bhar diya', 'admit': 'Admit card aaya', 'given': 'Exam de diya', 'result': 'Result aaya'};
Color examStatusColor(String s) =>
    {'todo': cAmber, 'filled': const Color(0xFF338CED), 'admit': cViolet, 'given': const Color(0xFF14B8A6), 'result': cGreen}[s] ?? cAmber;

List<Doc> examForms() {
  final l = store.all('exams');
  // nearest exam date first, no date at the end
  l.sort((a, b) {
    final da = parseDate(a['examDate']) ?? parseDate(a['lastDate']), db = parseDate(b['examDate']) ?? parseDate(b['lastDate']);
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return da.compareTo(db);
  });
  return l;
}

String _countdown(DateTime d) {
  final n = daysBetween(today(), d);
  if (n > 1) return '$n din baad';
  if (n == 1) return 'Kal';
  if (n == 0) return 'Aaj';
  return '${-n} din pehle';
}

class ExamsPage extends StatelessWidget {
  const ExamsPage({super.key});

  @override
  Widget build(BuildContext context) {
    watch(context);
    final l = examForms();
    final fees = l.where((e) => (e['status'] ?? 'todo') != 'todo').fold<num>(0, (s, e) => s + ((e['fee'] ?? 0) as num));
    final filled = l.where((e) => e['status'] != 'todo' && e['status'] != null).length;
    final pending = l.where((e) => (e['status'] ?? 'todo') == 'todo').toList();
    final urgent = pending.where((e) {
      final d = parseDate(e['lastDate']);
      return d != null && daysBetween(today(), d) >= 0 && daysBetween(today(), d) <= 7;
    }).toList();
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return PageBody([
      PageHeader('📝 Exam forms', subtitle: 'Kaun sa form kab bhara, kitni fees, kab exam', actions: [
        Btn('+ Form add karo', small: true, onTap: () => examDialog(context, null)),
      ]),
      Row(children: [
        Expanded(child: _stat('Total forms', '${l.length}', P.accent)),
        SizedBox(width: narrow ? 8 : 14),
        Expanded(child: _stat('Bhar diye', '$filled', cGreen)),
        SizedBox(width: narrow ? 8 : 14),
        Expanded(child: _stat('Fees di', '₹${fees.round()}', cAmber)),
      ]),
      for (final e in urgent)
        Alert('⚠️ ${e['name']} ka form ${_countdown(parseDate(e['lastDate'])!).toLowerCase()} band ho raha hai (${fmtDateLong(parseDate(e['lastDate'])!)}). Jaldi bharo!', color: cRed),
      if (l.isEmpty)
        SCard(
          child: Column(children: [
            const Text('📝', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 8),
            Text('Abhi koi form nahi', style: ts(15, w: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('SSSC, SSC, Police… jo bhi form bharo yahan likh lo. Last date aur exam date yaad rahegi.', style: ts(12.5, c: P.muted), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Btn('+ Pehla form add karo', onTap: () => examDialog(context, null)),
          ]),
        ),
      for (final e in l) _ExamCard(e),
    ]);
  }

  Widget _stat(String label, String v, Color c) => SCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: ts(11, c: P.muted)),
          const SizedBox(height: 4),
          Text(v, style: ts(20, w: FontWeight.w800, c: c)),
        ]),
      );
}

class _ExamCard extends StatelessWidget {
  final Doc e;
  const _ExamCard(this.e);

  @override
  Widget build(BuildContext context) {
    final st = '${e['status'] ?? 'todo'}';
    final applied = parseDate(e['appliedOn']), last = parseDate(e['lastDate']), exam = parseDate(e['examDate']);
    Widget row(String icon, String label, DateTime? d, {bool warn = false}) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            SizedBox(width: 22, child: Text(icon, style: const TextStyle(fontSize: 14))),
            SizedBox(width: 92, child: Text(label, style: ts(12, c: P.muted))),
            Expanded(child: Text(d == null ? '—' : fmtDateLong(d), style: ts(13, w: FontWeight.w600))),
            if (d != null) Pill(_countdown(d), warn && daysBetween(today(), d) >= 0 && daysBetween(today(), d) <= 7 ? cRed : P.muted),
          ]),
        );
    return SCard(
      onTap: () => examDialog(context, e),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${e['name']}', style: ts(16, w: FontWeight.w800))),
          Pill(examStatusNames[st] ?? st, examStatusColor(st)),
        ]),
        row('🗓️', 'Form bhara', applied),
        row('⏰', 'Last date', last, warn: st == 'todo'),
        row('🎯', 'Exam date', exam),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            const SizedBox(width: 22, child: Text('💰', style: TextStyle(fontSize: 14))),
            SizedBox(width: 92, child: Text('Fees', style: ts(12, c: P.muted))),
            Text(e['fee'] == null ? '—' : '₹${e['fee']}', style: ts(13, w: FontWeight.w600)),
          ]),
        ),
        if ('${e['notes'] ?? ''}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('📌 ${e['notes']}', style: ts(12, c: P.muted))),
      ]),
    );
  }
}

Future<void> examDialog(BuildContext context, Doc? e) async {
  final name = TextEditingController(text: '${e?['name'] ?? ''}');
  final fee = TextEditingController(text: e?['fee'] == null ? '' : '${e!['fee']}');
  final notes = TextEditingController(text: '${e?['notes'] ?? ''}');
  String? applied = e?['appliedOn'], last = e?['lastDate'], exam = e?['examDate'];
  var status = '${e?['status'] ?? (e == null ? 'filled' : 'todo')}';
  if (e == null) applied = todayKey;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) {
        Widget dateBtn(String label, String? v, void Function(String?) setV) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                SizedBox(width: 92, child: Text(label, style: ts(12.5, c: P.muted))),
                Expanded(
                  child: Btn(v == null ? 'Date chuno' : fmtDateLong(parseDate(v)!), ghost: true, small: true, onTap: () async {
                    final d = await showDatePicker(context: c, initialDate: parseDate(v) ?? today(), firstDate: DateTime(2020), lastDate: DateTime(2035));
                    if (d != null) setS(() => setV(dkey(d)));
                  }),
                ),
                if (v != null) IconButton(icon: Icon(Icons.close, size: 16, color: P.muted), onPressed: () => setS(() => setV(null))),
              ]),
            );
        return AlertDialog(
          title: Text(e == null ? 'Naya exam form' : 'Form edit karo', style: ts(17, w: FontWeight.w700)),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Lab('Exam ka naam'),
                TextField(controller: name, style: ts(14), decoration: const InputDecoration(hintText: 'jaise: SSSC CGL 2027')),
                const SizedBox(height: 10),
                const Lab('Status'),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final s in examStatuses)
                    ChoiceChip(
                      label: Text(examStatusNames[s]!, style: ts(11.5, c: status == s ? Colors.white : P.text)),
                      selected: status == s,
                      selectedColor: examStatusColor(s),
                      backgroundColor: P.input,
                      side: BorderSide(color: P.border),
                      showCheckmark: false,
                      onSelected: (_) => setS(() => status = s),
                    ),
                ]),
                const SizedBox(height: 12),
                dateBtn('Form bhara', applied, (v) => applied = v),
                dateBtn('Last date', last, (v) => last = v),
                dateBtn('Exam date', exam, (v) => exam = v),
                const Lab('Fees (₹)'),
                TextField(controller: fee, style: ts(14), keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'jaise: 100')),
                const SizedBox(height: 10),
                const Lab('Note (optional)'),
                TextField(controller: notes, style: ts(14), decoration: const InputDecoration(hintText: 'Roll no., centre, login id…')),
              ]),
            ),
          ),
          actions: [
            if (e != null)
              TextButton(
                onPressed: () async {
                  if (await confirm(c, 'Ye form delete karein?')) {
                    store.delete('exams', e['id']);
                    if (c.mounted) Navigator.pop(c);
                  }
                },
                child: const Text('Delete', style: TextStyle(color: cRed)),
              ),
            TextButton(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: ts(13, c: P.muted))),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                final doc = {
                  'name': name.text.trim(),
                  'status': status,
                  'appliedOn': applied,
                  'lastDate': last,
                  'examDate': exam,
                  'fee': num.tryParse(fee.text.trim()),
                  'notes': notes.text.trim(),
                };
                if (e == null) {
                  store.add('exams', doc);
                } else {
                  store.update('exams', e['id'], doc);
                }
                Navigator.pop(c);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    ),
  );
}

/// Small helper so other pages can jump here.
void openExams(BuildContext context) => Shell.of(context)?.go(7);
