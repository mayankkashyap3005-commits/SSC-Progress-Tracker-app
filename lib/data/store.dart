import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// All collections the app uses. Every document is a plain map with:
///   _u : last update time (ms since epoch)  -> used for sync (last write wins)
///   _d : true when deleted (soft delete so deletes also sync)
const kCollections = [
  'settings', 'cutoffs', 'subjects', 'chapters', 'topics', 'formulas',
  'mistakes', 'targets', 'logs', 'subjtime', 'mocks', 'badges', 'badgedefs', 'pwidgets', 'exams', 'hourlines', 'daynotes',
];

typedef Doc = Map<String, dynamic>;
typedef ChangeHook = void Function(String col, String id, Doc doc);

/// Local-first data store. Source of truth on the device; persisted in
/// SharedPreferences (localStorage on web). SyncService mirrors it to Firestore.
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();

  final Map<String, Map<String, Doc>> _data = {for (final c in kCollections) c: {}};
  SharedPreferences? _prefs;
  Timer? _saveTimer;
  ChangeHook? onLocalChange; // set by SyncService
  final _rnd = Random();

  static const _key = 'sssc_store_v1';

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString(_key);
    for (final c in kCollections) {
      _data[c] = {};
    }
    if (raw != null) {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      for (final c in kCollections) {
        final col = (m[c] as Map<String, dynamic>?) ?? {};
        _data[c] = {for (final e in col.entries) e.key: Map<String, dynamic>.from(e.value as Map)};
      }
    }
    if (_data['settings']!['main'] == null) _seedDefaults();
    if (_data['badgedefs']!.isEmpty) _seedBadges();
  }

  void _seedDefaults() {
    final now = DateTime.now();
    // Seeds use _u = 1 so that any data already in the cloud always wins over them.
    _seed('settings', 'main', {
      'examName': 'SSSC 2027',
      'examDate': DateTime(now.year + 1, 3, 15).toIso8601String(),
      'dailyTarget': 240,
      'revDays': 7,
      'secondReminder': true,
      'reminderTime': '07:00',
      'notif': true,
      'planReminder': false,
      'theme': 'dark',
      'widgetStyle': 'both',
      'lockOn': false,
      'lockMethod': 'both',
      'pinHash': '',
      'offlineMode': true,
      'autoBackup': 'sunday',
      'mockTotal': 200,
      'onboarded': false,
    });
    _seed('cutoffs', 'cut0', {'name': 'Not Selected', 'min': 0, 'order': 0});
    _seed('cutoffs', 'cut1', {'name': 'Clerk', 'min': 130, 'order': 1});
    _seed('cutoffs', 'cut2', {'name': 'Income Tax Inspector', 'min': 160, 'order': 2});
  }

  void _seedBadges() {
    const d = [
      ('streak7', '🔥', '7-day streak', 'streak', 7),
      ('streak30', '💯', '30-day streak', 'streak', 30),
      ('ch50', '📚', '50 chapters', 'chapters', 50),
      ('clerk', '🎯', 'First Clerk', 'score', 130),
      ('inspector', '🏆', 'Inspector', 'score', 160),
      ('mocks10', '🧪', '10 mocks', 'mocks', 10),
      ('h100', '⏱️', '100 hours club', 'hours', 100),
      ('warrior', '⚔️', 'Week Warrior', 'goaldays', 7),
    ];
    for (var i = 0; i < d.length; i++) {
      _seed('badgedefs', d[i].$1, {'emoji': d[i].$2, 'name': d[i].$3, 'kind': d[i].$4, 'value': d[i].$5, 'order': i});
    }
  }

  /// Save right now (used by the home-screen widget's background tap).
  Future<void> flush() async {
    _saveTimer?.cancel();
    await _save();
  }

  /// Pick up changes another part of the phone (the widget) wrote while the app was in background.
  Future<void> reloadFromDisk() async {
    final p = _prefs;
    if (p == null) return;
    await p.reload();
    final raw = p.getString(_key);
    if (raw == null) return;
    final m = jsonDecode(raw) as Map<String, dynamic>;
    for (final c in kCollections) {
      final col = (m[c] as Map<String, dynamic>?) ?? {};
      for (final e in col.entries) {
        final disk = Map<String, dynamic>.from(e.value as Map);
        final cur = _data[c]![e.key];
        if (cur == null || ((disk['_u'] ?? 0) as num) > ((cur['_u'] ?? 0) as num)) {
          _data[c]![e.key] = disk;
          onLocalChange?.call(c, e.key, disk);
        }
      }
    }
    _changed();
  }

  void _seed(String col, String id, Doc doc) => put(col, id, {...doc, '_u': 1}, fromRemote: true);

  String newId() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
        List.generate(5, (_) => chars[_rnd.nextInt(chars.length)]).join();
  }

  // ---------- read ----------
  Doc get settings => _data['settings']!['main'] ?? {};
  T s<T>(String key, T fallback) {
    final v = settings[key];
    return v is T ? v : fallback;
  }

  Doc? get(String col, String id) {
    final d = _data[col]![id];
    if (d == null || d['_d'] == true) return null;
    return d;
  }

  /// Live docs (not deleted). Each map has 'id' added.
  List<Doc> all(String col, [bool Function(Doc d)? where]) {
    final out = <Doc>[];
    _data[col]!.forEach((id, d) {
      if (d['_d'] == true) return;
      final m = {...d, 'id': id};
      if (where == null || where(m)) out.add(m);
    });
    return out;
  }

  List<Doc> sorted(String col, [bool Function(Doc d)? where]) {
    final l = all(col, where);
    l.sort((a, b) => ((a['order'] ?? 0) as num).compareTo((b['order'] ?? 0) as num));
    return l;
  }

  // ---------- write ----------
  void put(String col, String id, Doc doc, {bool fromRemote = false}) {
    final d = Map<String, dynamic>.from(doc)..remove('id');
    if (!fromRemote) d['_u'] = DateTime.now().millisecondsSinceEpoch;
    _data[col]![id] = d;
    if (!fromRemote) onLocalChange?.call(col, id, d);
    _changed();
  }

  String add(String col, Doc doc) {
    final id = newId();
    put(col, id, doc);
    return id;
  }

  void update(String col, String id, Doc patch) {
    final cur = _data[col]![id] ?? {};
    put(col, id, {...cur, ...patch});
  }

  void setSetting(String key, dynamic value) => update('settings', 'main', {key: value});

  void delete(String col, String id) {
    final cur = _data[col]![id];
    if (cur == null) return;
    put(col, id, {...cur, '_d': true});
  }

  /// Merge a doc that came from the cloud (last write wins).
  bool mergeRemote(String col, String id, Doc remote) {
    final local = _data[col]![id];
    final ru = (remote['_u'] ?? 0) as num;
    final lu = (local?['_u'] ?? -1) as num;
    if (local == null || ru > lu) {
      put(col, id, remote, fromRemote: true);
      return true;
    }
    return false;
  }

  /// Every doc incl. deleted, for upload / backup.
  Map<String, Map<String, Doc>> raw() => _data;

  String exportJson() => jsonEncode({'app': 'sssc_tracker', 'version': 1, 'at': DateTime.now().toIso8601String(), 'data': _data});

  void importJson(String text) {
    final m = jsonDecode(text) as Map<String, dynamic>;
    final data = (m['data'] ?? m) as Map<String, dynamic>;
    for (final c in kCollections) {
      final col = (data[c] as Map<String, dynamic>?) ?? {};
      // mark everything currently present as deleted, then put backup docs
      for (final id in _data[c]!.keys.toList()) {
        if (!col.containsKey(id)) delete(c, id);
      }
      for (final e in col.entries) {
        put(c, e.key, Map<String, dynamic>.from(e.value as Map));
      }
    }
  }

  void _changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  Future<void> _save() async {
    await _prefs?.setString(_key, jsonEncode(_data));
  }
}

final store = Store.i;
