import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/store.dart';
import '../../data/sync.dart';
import '../../logic/rules.dart';
import '../../main.dart' show hashPin;
import '../../platform/phone.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'subjects.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    watch(context);
    return PageBody([
      const PageHeader('⚙️ Settings', subtitle: 'Exam, targets, cutoffs, theme, backup, lock'),
      _account(context),
      RGrid([_theme(), _exam(context)]),
      RGrid([_cutoffs(context), _subjects(context)]),
      RGrid([_revision(context), _lock(context)]),
      RGrid([_backup(context), _misc()]),
      _badges(context),
      Center(child: Text('SSSC Tracker · v1.0', style: ts(11, c: P.muted))),
    ]);
  }

  Widget _row(String label, Widget trailing, {String? sub}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: ts(13.5)),
              if (sub != null) Text(sub, style: ts(11, c: P.muted)),
            ]),
          ),
          trailing,
        ]),
      );

  Widget _switch(String key, bool fallback) => Switch(value: store.s<bool>(key, fallback), activeThumbColor: P.accent, onChanged: (v) => store.setSetting(key, v));

  Widget _account(BuildContext context) {
    final u = sync.user;
    return SCard(
      child: Row(children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: P.accent.withValues(alpha: .2),
          backgroundImage: u?.photoURL != null ? NetworkImage(u!.photoURL!) : null,
          child: u?.photoURL == null ? const Text('👤') : null,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u == null ? 'Login nahi hai' : (u.displayName ?? 'Logged in'), style: ts(14.5, w: FontWeight.w700)),
            Text(
                !sync.configured
                    ? 'Cloud sync abhi set nahi hua · data sirf is device pe save hai'
                    : (u == null ? 'Google se login karo taaki phone aur website mein same data rahe' : '${u.email ?? ''} · phone + website sync on'),
                style: ts(11.5, c: P.muted)),
          ]),
        ),
        const SyncChip(),
        const SizedBox(width: 10),
        if (sync.configured)
          u == null
              ? Btn('Google login', onTap: () async {
                  final e = await sync.signIn();
                  if (e != null && context.mounted) toast(context, e);
                })
              : Btn('Logout', ghost: true, onTap: () async {
                  if (await confirm(context, 'Logout karna hai? Is device ka data rahega.', yes: 'Logout')) await sync.signOut();
                }),
      ]),
    );
  }

  Widget _theme() {
    final accent = store.s<num>('accentColor', 0).toInt();
    final glass = store.s<num>('cardGlass', 0).toDouble();
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('🎨 Theme'),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final p in palettes)
            GestureDetector(
              onTap: () => store.setSetting('theme', p.key),
              child: Column(children: [
                Container(
                  width: 64,
                  height: 46,
                  decoration: BoxDecoration(
                    color: p.bgGradient == null ? p.bg : null,
                    gradient: p.bgGradient,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: P.key == p.key ? P.accent : P.border, width: P.key == p.key ? 2.5 : 1),
                  ),
                  padding: const EdgeInsets.all(8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(height: 6, width: 30, decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(3))),
                    const SizedBox(height: 5),
                    Container(height: 12, decoration: BoxDecoration(color: p.card, borderRadius: BorderRadius.circular(4), border: Border.all(color: p.border))),
                  ]),
                ),
                const SizedBox(height: 5),
                SizedBox(width: 70, child: Text(p.name, textAlign: TextAlign.center, style: ts(10.5, c: P.key == p.key ? P.text : P.muted))),
              ]),
            ),
        ]),
        const SizedBox(height: 16),
        const H3('✨ Customize'),
        const Lab('Accent colour (buttons, highlights)'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          GestureDetector(
            onTap: () => store.setSetting('accentColor', 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: accent == 0 ? P.text : P.border, width: accent == 0 ? 2 : 1)),
              child: Text('Theme wala', style: ts(11.5)),
            ),
          ),
          for (final c in accentChoices)
            GestureDetector(
              onTap: () => store.setSetting('accentColor', c.toARGB32()),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: accent == c.toARGB32() ? P.text : Colors.transparent, width: 2.5)),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        _row('Cards ki transparency', Text(glass == 0 ? 'Default' : '${glass.round()}%', style: ts(13, w: FontWeight.w700))),
        Slider(value: glass.clamp(0, 90), min: 0, max: 90, divisions: 9, onChanged: (v) => store.setSetting('cardGlass', v.round())),
      ]),
    );
  }

  Widget _exam(BuildContext context) => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H3('🎯 Exam & targets'),
          _row(
              'Exam',
              Btn(store.s<String>('examName', 'SSSC 2027'), ghost: true, small: true, onTap: () async {
                final v = await askText(context, 'Exam ka naam', initial: store.s<String>('examName', ''));
                if (v != null && v.isNotEmpty) store.setSetting('examName', v);
              })),
          _row(
              'Exam date',
              Btn(fmtDateLong(examDate()), ghost: true, small: true, onTap: () async {
                final d = await showDatePicker(context: context, initialDate: examDate(), firstDate: DateTime(2025), lastDate: DateTime(2035));
                if (d != null) store.setSetting('examDate', d.toIso8601String());
              }),
              sub: '${daysLeft()} din bache'),
          _row('Daily target', Text(fmtHours(dailyTarget), style: ts(14, w: FontWeight.w800))),
          Slider(
            value: dailyTarget.toDouble().clamp(60, 720),
            min: 60,
            max: 720,
            divisions: 22,
            label: fmtHours(dailyTarget),
            onChanged: (v) => store.setSetting('dailyTarget', v.round()),
          ),
          _row(
              'Mock total marks',
              Btn('${store.s<num>('mockTotal', 200)}', ghost: true, small: true, onTap: () async {
                final v = await askText(context, 'Mock total marks', initial: '${store.s<num>('mockTotal', 200)}', number: true);
                final n = int.tryParse(v ?? '');
                if (n != null && n > 0) store.setSetting('mockTotal', n);
              })),
        ]),
      );

  Widget _cutoffs(BuildContext context) {
    final cl = cutoffs();
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H3('🗺️ Mock cutoffs'),
        for (var i = 0; i < cl.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Text(cutoffIcon(i, cl.length), style: TextStyle(color: cutoffColor(i, cl.length), fontSize: 15)),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    final v = await askText(context, 'Level ka naam', initial: '${cl[i]['name']}');
                    if (v != null && v.isNotEmpty) store.update('cutoffs', cl[i]['id'], {'name': v});
                  },
                  child: Text('${cl[i]['name']}', style: ts(13.5, w: FontWeight.w600)),
                ),
              ),
              Btn(i == 0 ? '0+' : '${cl[i]['min']}+', ghost: true, small: true, onTap: i == 0 ? null : () async {
                final v = await askText(context, '${cl[i]['name']} ke liye minimum marks', initial: '${cl[i]['min']}', number: true);
                final n = num.tryParse(v ?? '');
                if (n != null) store.update('cutoffs', cl[i]['id'], {'min': n});
              }),
              if (i > 0 && cl.length > 2)
                IconButton(icon: Icon(Icons.close, size: 17, color: P.muted), onPressed: () => store.delete('cutoffs', cl[i]['id']))
              else
                const SizedBox(width: 40),
            ]),
          ),
        Ghost('+ Level', () async {
          final n = await askText(context, 'Naya level ka naam', hint: 'jaise: Assistant');
          if (n == null || n.isEmpty || !context.mounted) return;
          final m = num.tryParse(await askText(context, 'Minimum marks', number: true) ?? '');
          if (m != null) store.add('cutoffs', {'name': n, 'min': m, 'order': cl.length});
        }),
      ]),
    );
  }

  Widget _subjects(BuildContext context) {
    final subs = subjects();
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H3('📚 Subjects'),
        for (var i = 0; i < subs.length; i++)
          Row(children: [
            Text('${subs[i]['emoji'] ?? '📘'}  ', style: ts(14)),
            Expanded(child: Text('${subs[i]['name']}', style: ts(13.5))),
            IconButton(
                icon: Icon(Icons.arrow_upward, size: 17, color: P.muted),
                onPressed: i == 0
                    ? null
                    : () {
                        store.update('subjects', subs[i]['id'], {'order': i - 1});
                        store.update('subjects', subs[i - 1]['id'], {'order': i});
                      }),
            IconButton(
                icon: Icon(Icons.edit_outlined, size: 17, color: P.muted),
                onPressed: () async {
                  final v = await askText(context, 'Subject ka naam', initial: '${subs[i]['name']}');
                  if (v != null && v.isNotEmpty) store.update('subjects', subs[i]['id'], {'name': v});
                }),
            IconButton(
                icon: Icon(Icons.delete_outline, size: 17, color: P.muted),
                onPressed: () async {
                  if (await confirm(context, '"${subs[i]['name']}" aur iske saare chapters delete ho jayenge?')) deleteSubject(subs[i]['id']);
                }),
          ]),
        const SizedBox(height: 6),
        Ghost('+ Subject', () => addSubjectDialog(context)),
      ]),
    );
  }

  Widget _revision(BuildContext context) => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H3('🔔 Revision reminder'),
          _row(
              'Chapter done hone ke kitne din baad',
              Btn(revIntervals().join(', '), ghost: true, small: true, onTap: () async {
                final v = await askText(context, 'Revision ke din (comma se alag)', initial: revIntervals().join(', '), hint: '5, 11, 21');
                if (v == null) return;
                final l = parseIntervals(v);
                if (l.isEmpty) {
                  if (context.mounted) toast(context, 'Kam se kam ek din likho, jaise 5, 11, 21');
                  return;
                }
                store.setSetting('revIntervals', l.join(','));
              }),
              sub: 'Us din reminder aayega aur revision apne aap aaj ke targets mein aa jayega. Har subject ka alag bhi rakh sakte ho (Subjects mein subject pe ••• dabao).'),
          _row(
              'Phone notification',
              Switch(
                  value: store.s<bool>('notif', true),
                  activeThumbColor: P.accent,
                  onChanged: (v) async {
                    store.setSetting('notif', v);
                    if (v) await phone.askNotificationPermission();
                  }),
              sub: isAndroid ? 'Subah ${store.s<String>('reminderTime', '07:00')} baje' : 'Sirf phone app mein aata hai'),
          if (isAndroid) Padding(padding: const EdgeInsets.only(bottom: 12), child: Btn('Test notification bhejo', ghost: true, small: true, onTap: () => phone.testNotification())),
          _row(
              'Reminder time',
              Btn(store.s<String>('reminderTime', '07:00'), ghost: true, small: true, onTap: () async {
                final parts = store.s<String>('reminderTime', '07:00').split(':');
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])));
                if (t != null) store.setSetting('reminderTime', '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
              })),
          _row('Dusra reminder (agar miss ho)', _switch('secondReminder', true)),
          _row('Raat ko "Plan kal" reminder', _switch('planReminder', false)),
        ]),
      );

  Widget _badges(BuildContext context) {
    final l = badgeList();
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H3('🏅 Badges customize'),
        Text('Khud decide karo kaunsa badge kab milega, jaise 15 din streak pe 🔥.', style: ts(11.5, c: P.muted)),
        const SizedBox(height: 10),
        for (final b in l)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Text('${b['emoji']}', style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${b['name']}', style: ts(13.5, w: FontWeight.w600)),
                  Text(badgeDesc(b), style: ts(11, c: P.muted)),
                ]),
              ),
              if (badgeUnlocked(b['id'])) const Pill('Mila', cGreen),
              IconButton(icon: Icon(Icons.edit_outlined, size: 17, color: P.muted), onPressed: () => badgeDialog(context, b)),
              IconButton(
                  icon: Icon(Icons.delete_outline, size: 17, color: P.muted),
                  onPressed: () async {
                    if (await confirm(context, '"${b['name']}" badge hatana hai?')) {
                      store.delete('badgedefs', b['id']);
                      store.delete('badges', b['id']);
                    }
                  }),
            ]),
          ),
        const SizedBox(height: 6),
        Ghost('+ Naya badge', () => badgeDialog(context, null)),
      ]),
    );
  }

  Widget _lock(BuildContext context) {
    final on = store.s<bool>('lockOn', false) && store.s<String>('pinHash', '').isNotEmpty;
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('🔒 App lock'),
        _row(
            'PIN lock',
            Switch(
              value: on,
              activeThumbColor: P.accent,
              onChanged: (v) async {
                if (!v) {
                  store.setSetting('lockOn', false);
                  return;
                }
                final pin = await _askPin(context);
                if (pin != null) {
                  store.setSetting('pinHash', hashPin(pin));
                  store.setSetting('lockOn', true);
                }
              },
            ),
            sub: 'App kholne pe 4-digit PIN'),
        if (on && isAndroid) ...[
          const Lab('Kaise kholein'),
          Seg(const ['Sirf PIN', 'Fingerprint + PIN'], store.s<String>('lockMethod', 'both') == 'pin' ? 0 : 1,
              (i) => store.setSetting('lockMethod', i == 0 ? 'pin' : 'both')),
          const SizedBox(height: 10),
        ],
        if (on)
          Btn('PIN badlo', ghost: true, small: true, onTap: () async {
            final pin = await _askPin(context);
            if (pin != null) store.setSetting('pinHash', hashPin(pin));
          }),
        const SizedBox(height: 10),
        Text('PIN bhool gaye to lock screen pe Google login se reset ho jayega.', style: ts(11, c: P.muted)),
      ]),
    );
  }

  Future<String?> _askPin(BuildContext context) async {
    final a = await askText(context, 'Naya 4-digit PIN', number: true);
    if (a == null || !RegExp(r'^\d{4}$').hasMatch(a)) {
      if (a != null && context.mounted) toast(context, 'PIN 4 number ka hona chahiye');
      return null;
    }
    if (!context.mounted) return null;
    final b = await askText(context, 'PIN dobara likho', number: true);
    if (b != a) {
      if (context.mounted) toast(context, 'PIN match nahi hua');
      return null;
    }
    return a;
  }

  Widget _backup(BuildContext context) => SCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const H3('💾 Backup & export'),
          Text('Login karke sync on ho to data cloud mein bhi rehta hai. Extra safety ke liye backup copy rakho.', style: ts(11.5, c: P.muted, h: 1.4)),
          const SizedBox(height: 10),
          Btn('📋 Backup copy karo (JSON)', ghost: true, expand: true, onTap: () async {
            await Clipboard.setData(ClipboardData(text: store.exportJson()));
            if (context.mounted) toast(context, 'Backup clipboard mein copy ho gaya. Kahin paste karke save karo.');
          }),
          const SizedBox(height: 8),
          Btn('♻️ Backup se restore', ghost: true, expand: true, onTap: () async {
            final v = await askText(context, 'Backup JSON yahan paste karo');
            if (v == null || v.isEmpty || !context.mounted) return;
            if (!await confirm(context, 'Abhi ka data backup se replace ho jayega. Pakka?', yes: 'Restore')) return;
            try {
              store.importJson(v);
              if (context.mounted) toast(context, 'Restore ho gaya');
            } catch (e) {
              if (context.mounted) toast(context, 'Galat backup: $e');
            }
          }),
          const SizedBox(height: 8),
          Btn('📊 Excel (CSV) copy karo', ghost: true, expand: true, onTap: () async {
            await Clipboard.setData(ClipboardData(text: csvExport()));
            if (context.mounted) toast(context, 'CSV copy ho gaya. Excel/Sheets mein paste karo.');
          }),
          const SizedBox(height: 12),
          _row('Auto backup', Text(store.s<String>('autoBackup', 'sunday') == 'off' ? 'Off' : 'Har Sunday', style: ts(12.5, c: P.muted))),
        ]),
      );

  Widget _misc() {
    final op = store.s<num>('widgetOpacity', 90).toDouble();
    final bg = store.s<num>('widgetBg', 0xFF17171D).toInt();
    final size = store.s<String>('widgetTextSize', 'normal');
    const bgs = [0xFF17171D, 0xFF000000, 0xFFFFFFFF, 0xFF0E1C33, 0xFF3B1A6E, 0xFF13281E, 0xFFE8618C, 0xFF338CED];
    return SCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H3('📱 Home screen widget'),
        if (!isAndroid) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Widget sirf phone app mein hota hai.', style: ts(11.5, c: P.muted))),
        const Lab('Kya dikhe'),
        Seg(const ['Streak', 'Targets', 'Dono'], ['streak', 'targets', 'both'].indexOf(store.s<String>('widgetStyle', 'both')),
            (i) => store.setSetting('widgetStyle', ['streak', 'targets', 'both'][i])),
        const SizedBox(height: 12),
        const Lab('Background colour'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in bgs)
            GestureDetector(
              onTap: () => store.setSetting('widgetBg', c),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: bg == c ? P.accent : P.border, width: bg == c ? 3 : 1)),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        _row('Opacity (kitna dikhe)', Text('${op.round()}%', style: ts(13, w: FontWeight.w700))),
        Slider(value: op.clamp(0, 100), min: 0, max: 100, divisions: 20, onChanged: (v) => store.setSetting('widgetOpacity', v.round())),
        const Lab('Text size'),
        Seg(const ['Chhota', 'Normal', 'Bada'], ['small', 'normal', 'large'].indexOf(size), (i) => store.setSetting('widgetTextSize', ['small', 'normal', 'large'][i])),
        const SizedBox(height: 10),
        Text('Widget pe target ko tap karke wahin tick kar sakte ho, app kholne ki zarurat nahi.', style: ts(11.5, c: P.muted)),
        const SizedBox(height: 14),
        const H3('📴 Offline'),
        _row('Offline mode', _switch('offlineMode', true), sub: 'Bina net ke sab kaam karega, net aane pe sync'),
      ]),
    );
  }
}

Future<void> badgeDialog(BuildContext context, Doc? b) async {
  final emoji = TextEditingController(text: '${b?['emoji'] ?? '🏅'}');
  final name = TextEditingController(text: '${b?['name'] ?? ''}');
  final value = TextEditingController(text: '${b?['value'] ?? 15}');
  var kind = (b?['kind'] ?? 'streak') as String;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(b == null ? 'Naya badge' : 'Badge edit', style: ts(16, w: FontWeight.w700)),
        content: SizedBox(
          width: 400,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              SizedBox(width: 70, child: TextField(controller: emoji, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: name, decoration: const InputDecoration(hintText: 'Badge ka naam'))),
            ]),
            const SizedBox(height: 10),
            const Lab('Kab milega'),
            DropdownButtonFormField<String>(
              initialValue: kind,
              items: [for (final e in badgeKinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: (v) => set(() => kind = v ?? kind),
            ),
            const SizedBox(height: 8),
            TextField(controller: value, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Kitna (jaise 15)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    ),
  );
  final v = int.tryParse(value.text.trim());
  if (ok != true || v == null || v <= 0) return;
  final doc = {
    'emoji': emoji.text.trim().isEmpty ? '🏅' : emoji.text.trim(),
    'name': name.text.trim().isEmpty ? badgeKinds[kind]! : name.text.trim(),
    'kind': kind,
    'value': v,
  };
  if (b == null) {
    store.add('badgedefs', {...doc, 'order': badgeList().length});
  } else {
    store.update('badgedefs', b['id'], doc);
    store.delete('badges', b['id']); // re-check with the new rule
  }
  checkBadges();
}

String csvExport() {
  String q(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
  final b = StringBuffer('Subject,Chapter,Status,Level,Topics done,Topics total,Revisions,Last revised,Next revision,Weightage\n');
  for (final s in subjects()) {
    for (final ch in chaptersOf(s['id'])) {
      final t = topicsOf(ch['id']);
      b.writeln([
        q(s['name']), q(ch['name']), q(statusNames[chapterStatus(ch)]), q(levelName(ch['level'] as String?)),
        t.where((x) => x['done'] == true).length, t.length, ch['revCount'] ?? 0, q(ch['lastRevised'] ?? ''), q(nextRevisionDate(ch) == null ? '' : dkey(nextRevisionDate(ch)!)), ch['weight'] ?? '',
      ].join(','));
    }
  }
  b.writeln('\nDate,Minutes,Sleep,Breaks');
  final logs = store.all('logs')..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
  for (final l in logs) {
    b.writeln('${l['id']},${l['minutes'] ?? 0},${l['sleep'] ?? ''},${l['breaks'] ?? ''}');
  }
  b.writeln('\nMock,Type,Date,Score,Total');
  for (final m in mocks()) {
    b.writeln('${q(m['name'])},${m['type']},${m['date']},${m['score']},${m['total']}');
  }
  return b.toString();
}

// Shell import kept for navigation helpers used by other pages.
void goSettings(BuildContext c) => Shell.of(c)?.go(6);
