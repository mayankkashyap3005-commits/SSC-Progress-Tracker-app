import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import 'data/store.dart';
import 'data/sync.dart';
import 'logic/pwidgets.dart';
import 'logic/rules.dart';
import 'platform/phone.dart';
import 'ui/pages/road.dart' show seedHourLines;
import 'ui/shell.dart';
import 'ui/theme.dart';
import 'ui/widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  seedPWidgets();
  seedHourLines();
  runApp(const App());
  sync.init(); // not awaited: app opens even when offline
  phone.init();
}

String hashPin(String pin) => sha256.convert(utf8.encode('sssc:$pin')).toString();

final Listenable _appListenable = Listenable.merge([store, sync]);

/// Rebuilds MaterialApp only when the theme changes.
class _ThemeWatch extends ChangeNotifier {
  static String _sig() => '${store.s<String>('theme', 'dark')}|${store.settings['accentColor']}|${store.settings['cardGlass']}';
  String _last = _sig();
  _ThemeWatch() {
    store.addListener(() {
      final t = _sig();
      if (t != _last) {
        _last = t;
        notifyListeners();
      }
    });
  }
}

final _themeOnly = _ThemeWatch();

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeOnly,
      builder: (context, _) => StoreScope(
        notifier: _appListenable,
        child: MaterialApp(
          title: 'SSSC Tracker',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: const Root(),
        ),
      ),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> with WidgetsBindingObserver {
  bool locked = store.s<bool>('lockOn', false) && store.s<String>('pinHash', '').isNotEmpty;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) _pausedAt ??= DateTime.now();
    if (s == AppLifecycleState.resumed) {
      store.reloadFromDisk().then((_) => autoRevisionTargets());
      final p = _pausedAt;
      _pausedAt = null;
      if (p != null && DateTime.now().difference(p).inSeconds >= 60 && store.s<bool>('lockOn', false) && store.s<String>('pinHash', '').isNotEmpty) {
        setState(() => locked = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final p = P;
    Widget child;
    if (locked) {
      child = LockScreen(onUnlock: () => setState(() => locked = false));
    } else if (!store.s<bool>('onboarded', false)) {
      child = const Onboarding();
    } else {
      child = const Shell();
    }
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(color: p.bgGradient == null ? p.bg : null, gradient: p.bgGradient),
        child: child,
      ),
    );
  }
}

// ---------------- Onboarding ----------------
class Onboarding extends StatefulWidget {
  const Onboarding({super.key});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final name = TextEditingController(text: store.s<String>('examName', 'SSSC 2027'));
  DateTime date = examDate();
  int target = dailyTarget;
  final subj = TextEditingController(text: 'Quantitative Aptitude, Reasoning, General Awareness, English, Computer Knowledge, Current Affairs');
  String? msg;
  bool busy = false;

  Future<void> _login() async {
    setState(() => busy = true);
    final r = await sync.signIn();
    setState(() {
      busy = false;
      msg = r ?? 'Login ho gaya ✓ Purana data sync ho raha hai';
    });
    // If this account already has data, skip setup.
    await Future.delayed(const Duration(seconds: 2));
    if (store.s<bool>('onboarded', false) && mounted) setState(() {});
  }

  void _start() {
    store.setSetting('examName', name.text.trim().isEmpty ? 'SSSC' : name.text.trim());
    store.setSetting('examDate', date.toIso8601String());
    store.setSetting('dailyTarget', target);
    if (subjects().isEmpty) {
      const emojis = {'quant': '🔢', 'reason': '🧩', 'general': '🌍', 'english': '📖', 'computer': '💻', 'current': '📰', 'hindi': '📝', 'science': '🔬', 'history': '🏛️'};
      var i = 0;
      for (final raw in subj.text.split(',')) {
        final n = raw.trim();
        if (n.isEmpty) continue;
        final e = emojis.entries.firstWhere((x) => n.toLowerCase().contains(x.key), orElse: () => const MapEntry('', '📘')).value;
        store.add('subjects', {'name': n, 'emoji': e, 'order': i++});
      }
    }
    store.setSetting('onboarded', true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Logo(size: 60),
              const SizedBox(height: 18),
              Text('SSSC Study Tracker', style: ts(28, w: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Shuru karne se pehle thodi jaankari bharo. Baad mein Settings se badal sakte ho.', style: ts(14, c: P.muted, h: 1.4)),
              const SizedBox(height: 18),
              if (sync.ready) ...[
                SCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sync.user == null ? 'Phone aur website dono pe same data chahiye?' : 'Logged in: ${sync.user!.email}', style: ts(14, w: FontWeight.w600)),
                    const SizedBox(height: 10),
                    if (sync.user == null) Btn(busy ? 'Ruko…' : 'Google se login karo', onTap: busy ? null : _login, expand: true),
                    if (msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg!, style: ts(12, c: P.muted))),
                  ]),
                ),
                const SizedBox(height: 14),
              ],
              SCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Lab('Exam ka naam'),
                  TextField(controller: name),
                  const SizedBox(height: 12),
                  const Lab('Exam date'),
                  Btn('📅 ${fmtDateLong(date)}', ghost: true, onTap: () async {
                    final d = await showDatePicker(context: context, initialDate: date, firstDate: today(), lastDate: today().add(const Duration(days: 1500)));
                    if (d != null) setState(() => date = d);
                  }),
                  const SizedBox(height: 12),
                  Lab('Roz kitne ghante padhoge: ${fmtMin(target)}'),
                  Slider(value: target.toDouble(), min: 60, max: 600, divisions: 18, onChanged: (v) => setState(() => target = v.round())),
                  const SizedBox(height: 4),
                  const Lab('Subjects (comma se alag karo)'),
                  TextField(controller: subj, maxLines: 3),
                ]),
              ),
              const SizedBox(height: 16),
              Btn('Shuru karo 🚀', onTap: _start, expand: true),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------- Lock screen ----------------
class LockScreen extends StatefulWidget {
  final VoidCallback onUnlock;
  const LockScreen({super.key, required this.onUnlock});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String pin = '';
  bool wrong = false;
  bool bio = false;

  @override
  void initState() {
    super.initState();
    if (store.s<String>('lockMethod', 'both') != 'pin') {
      phone.canUseBiometric().then((ok) {
        if (!mounted || !ok) return;
        setState(() => bio = true);
        _bio();
      });
    }
  }

  Future<void> _bio() async {
    if (await phone.authenticate()) widget.onUnlock();
  }

  void _tap(String k) {
    if (k == '⌫') {
      setState(() => pin = pin.isEmpty ? '' : pin.substring(0, pin.length - 1));
      return;
    }
    if (pin.length >= 4) return;
    setState(() {
      pin += k;
      wrong = false;
    });
    if (pin.length == 4) {
      if (hashPin(pin) == store.s<String>('pinHash', '')) {
        widget.onUnlock();
      } else {
        setState(() {
          wrong = true;
          pin = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget key(String k) => GestureDetector(
          onTap: k.isEmpty ? null : () => _tap(k),
          child: Container(
            width: 72,
            height: 72,
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: k.isEmpty ? Colors.transparent : P.card, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(k, style: ts(26)),
          ),
        );
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Logo(size: 64),
            const SizedBox(height: 18),
            Text('PIN daalo', style: ts(20, w: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(wrong ? 'Galat PIN, dobara try karo' : 'App lock on hai', style: ts(13, c: wrong ? cRed : P.muted)),
            const SizedBox(height: 22),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < 4; i++)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: i < pin.length ? P.accent : null, border: Border.all(color: P.muted, width: 2)),
                ),
            ]),
            const SizedBox(height: 26),
            for (final row in [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['', '0', '⌫']
            ])
              Row(mainAxisSize: MainAxisSize.min, children: [for (final k in row) key(k)]),
            if (bio)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: IconButton(iconSize: 44, icon: Icon(Icons.fingerprint, color: P.accent), onPressed: _bio),
              ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () async {
                if (sync.user != null) {
                  final ok = await confirm(context, 'Google account se verify karke PIN hatana hai?', yes: 'Haan');
                  if (!ok) return;
                  final r = await sync.signIn();
                  if (r == null) {
                    store.setSetting('lockOn', false);
                    store.setSetting('pinHash', '');
                    widget.onUnlock();
                  }
                } else if (context.mounted) {
                  toast(context, 'PIN reset ke liye pehle Google login hona chahiye');
                }
              },
              child: Text('PIN bhool gaye?', style: ts(13, c: P.muted)),
            ),
          ]),
        ),
      ),
    );
  }
}
