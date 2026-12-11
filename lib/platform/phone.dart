import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:home_widget/home_widget.dart';
import 'package:local_auth/local_auth.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/store.dart';
import '../logic/motivation.dart';
import '../logic/pwidgets.dart';
import '../logic/rules.dart';

bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Phone-only features: fingerprint, reminders, home screen widget.
class Phone {
  Phone._();
  static final Phone i = Phone._();

  final _notif = FlutterLocalNotificationsPlugin();
  final _auth = LocalAuthentication();
  bool _ready = false;

  /// Set when the app is opened from a widget (sssc://widgets, sssc://addtarget).
  final launchUri = ValueNotifier<Uri?>(null);
  Timer? _debounce;
  String _lastSig = '';

  Future<void> init() async {
    if (!isAndroid) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      }
      await _notif.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
      _ready = true;
    } catch (e) {
      debugPrint('notif init failed: $e');
    }
    try {
      await HomeWidget.registerInteractivityCallback(widgetTapCallback);
    } catch (e) {
      debugPrint('widget callback: $e');
    }
    try {
      launchUri.value = await HomeWidget.initiallyLaunchedFromHomeWidget();
      HomeWidget.widgetClicked.listen((u) {
        if (u != null) launchUri.value = u;
      });
    } catch (e) {
      debugPrint('widget launch: $e');
    }
    store.addListener(_onChange);
    _onChange();
  }

  void _onChange() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () {
      updateWidget();
      final s = store.settings;
      final sig = [
        s['notif'], s['reminderTime'], s['secondReminder'], s['planReminder'], s['revIntervals'],
        for (final d in _nextDays()) _dueOn(d),
      ].join('|');
      if (sig != _lastSig) {
        _lastSig = sig;
        scheduleReminders();
      }
    });
  }

  Future<bool> askNotificationPermission() async {
    if (!isAndroid) return false;
    final a = _notif.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await a?.requestNotificationsPermission() ?? false;
  }

  List<DateTime> _nextDays() => List.generate(7, (i) => today().add(Duration(days: i)));

  /// Number of done chapters whose revision is due on or before [day].
  int _dueOn(DateTime day) => revisionDue(includeTomorrow: false, on: day).length;

  static const _channel = AndroidNotificationDetails('reminders', 'Reminders',
      channelDescription: 'Revision aur plan reminders', importance: Importance.high, priority: Priority.high);

  Future<void> scheduleReminders() async {
    if (!_ready) return;
    await _notif.cancelAll();
    if (!store.s<bool>('notif', true)) return;
    final parts = store.s<String>('reminderTime', '07:00').split(':');
    final hh = int.tryParse(parts[0]) ?? 7, mm = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    final now = tz.TZDateTime.now(tz.local);
    var id = 10;
    for (final d in _nextDays()) {
      final n = _dueOn(d);
      final at = tz.TZDateTime(tz.local, d.year, d.month, d.day, hh, mm);
      if (n > 0 && at.isAfter(now)) {
        await _schedule(id, at, pick(revTitles), fill(pick(revBodies), n, daysLeft()));
        if (store.s<bool>('secondReminder', true)) {
          final at2 = at.add(const Duration(hours: 4));
          if (at2.isAfter(now)) await _schedule(id + 100, at2, pick(nudgeTitles), fill(pick(nudgeBodies), n, daysLeft()));
        }
      }
      if (store.s<bool>('planReminder', false)) {
        final p = tz.TZDateTime(tz.local, d.year, d.month, d.day, 21, 30);
        if (p.isAfter(now)) await _schedule(id + 200, p, pick(planTitles), pick(planBodies));
      }
      id++;
    }
  }

  Future<void> _schedule(int id, tz.TZDateTime at, String title, String body) => _notif.zonedSchedule(
        id: id,
        scheduledDate: at,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(android: _channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );

  Future<void> testNotification() async {
    if (!_ready) return;
    await askNotificationPermission();
    await _notif.show(id: 1, title: pick(revTitles), body: fill(pick(revBodies), 3, daysLeft()), notificationDetails: const NotificationDetails(android: _channel));
  }

  // ---------- home screen widget ----------
  static const todoWidget = 'com.sssc.tracker.StudyWidgetProvider';
  static const progressWidget = 'com.sssc.tracker.ProgressWidgetProvider';

  Future<void> updateWidget() async {
    if (!isAndroid) return;
    try {
      await writeWidgetData();
      await HomeWidget.updateWidget(qualifiedAndroidName: todoWidget);
      await writeProgressWidgets();
      await HomeWidget.updateWidget(qualifiedAndroidName: progressWidget);
    } catch (e) {
      debugPrint('widget update failed: $e');
    }
  }

  /// Asks the launcher to put a widget on the home screen. Returns false if the phone can't.
  Future<bool> pinTodoWidget() async {
    if (!isAndroid) return false;
    if (await HomeWidget.isRequestPinWidgetSupported() != true) return false;
    await updateWidget();
    await HomeWidget.requestPinWidget(qualifiedAndroidName: todoWidget);
    return true;
  }

  Future<bool> pinProgressWidget(String designId) async {
    if (!isAndroid) return false;
    if (await HomeWidget.isRequestPinWidgetSupported() != true) return false;
    await HomeWidget.saveWidgetData<String>('pw_pending', designId);
    await updateWidget();
    await HomeWidget.requestPinWidget(qualifiedAndroidName: progressWidget);
    return true;
  }

  /// Progress widgets that are on the home screen now: (widget id, design id).
  Future<List<(int, String?)>> placedProgressWidgets() async {
    if (!isAndroid) return [];
    try {
      final l = await HomeWidget.getInstalledWidgets();
      final out = <(int, String?)>[];
      for (final w in l) {
        final id = w.androidWidgetId;
        if (id == null || !(w.androidClassName ?? '').contains('ProgressWidgetProvider')) continue;
        out.add((id, await HomeWidget.getWidgetData<String>('pw_$id')));
      }
      return out;
    } catch (e) {
      debugPrint('installed widgets: $e');
      return [];
    }
  }

  Future<bool> hasTodoWidget() async {
    if (!isAndroid) return false;
    try {
      return (await HomeWidget.getInstalledWidgets()).any((w) => (w.androidClassName ?? '').contains('StudyWidgetProvider'));
    } catch (_) {
      return false;
    }
  }

  Future<void> assignProgressWidget(int widgetId, String designId) async {
    await HomeWidget.saveWidgetData<String>('pw_$widgetId', designId);
    await updateWidget();
  }
  // ---------- fingerprint ----------
  Future<bool> canUseBiometric() async {
    if (!isAndroid) return false;
    try {
      return await _auth.isDeviceSupported() && (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate() async {
    if (!isAndroid) return false;
    try {
      return await _auth.authenticate(localizedReason: 'SSSC Tracker kholne ke liye fingerprint lagao', biometricOnly: true);
    } catch (_) {
      return false;
    }
  }
}

final phone = Phone.i;

/// Puts everything the home-screen widget shows into the widget's storage.
Future<void> writeWidgetData() async {
  final t = targetsOn(todayKey);
  final done = t.where((x) => x['done'] == true).length;
  final style = store.s<String>('widgetStyle', 'both');
  final bg = store.s<num>('widgetBg', 0xFF17171D).toInt();
  final c = Color(bg);
  final lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
  final op = store.s<num>('widgetOpacity', 90).toDouble();
  final size = store.s<String>('widgetTextSize', 'normal');
  Future<void> put<T>(String k, T v) => HomeWidget.saveWidgetData<T>(k, v);
  await put<String>('streak', checkedInToday() ? '🔥 ${streak()} din streak ✓' : '🔥 ${streak()} din streak · tap karo');
  await put<String>('studied', 'Aaj ${fmtMin(minutesOn(todayKey))} / ${fmtHours(dailyTarget)}');
  await put<String>('targetsTitle', "Today's targets  $done/${t.length}");
  await put<String>('daysLeft', '⏳ ${daysLeft()} din');
  await put<bool>('showStreak', style != 'targets');
  await put<bool>('showTargets', style != 'streak');
  await put<int>('bgColor', bg & 0xFFFFFF);
  await put<int>('bgAlpha', (op / 100 * 255).round().clamp(0, 255));
  await put<bool>('darkText', lum > 0.6 && op > 40);
  await put<int>('textScalePct', size == 'small' ? 85 : (size == 'large' ? 120 : 100));
  await put<String>('checkedIn', checkedInToday() ? '1' : '0');
  final rows = t.take(40).toList();
  await put<int>('tCount', rows.length);
  for (var i = 0; i < rows.length; i++) {
    await put<String>('t${i}_id', '${rows[i]['id']}');
    await put<String>('t${i}_title', '${rows[i]['title']}');
    await put<bool>('t${i}_done', rows[i]['done'] == true);
  }
}

/// Saves every progress-widget design where the phone widget can read it.
Future<void> writeProgressWidgets() async {
  final l = pwidgets();
  for (final d in l) {
    await HomeWidget.saveWidgetData<String>('pwd_${d['id']}', jsonEncode(resolvePW(d).toJson()));
  }
  await HomeWidget.saveWidgetData<String>('pw_first', l.isEmpty ? null : '${l.first['id']}');
}

/// Runs in the background when a target or the streak on the home-screen widget is tapped.
@pragma('vm:entry-point')
Future<void> widgetTapCallback(Uri? uri) async {
  if (uri == null) return;
  if (uri.host == 'toggle') {
    final id = uri.queryParameters['id'];
    if (id == null || id.isEmpty) return;
    await store.load();
    toggleTarget(id);
  } else if (uri.host == 'checkin') {
    await store.load();
    checkInToday();
  } else {
    return;
  }
  await store.flush();
  await writeWidgetData();
  await HomeWidget.updateWidget(qualifiedAndroidName: Phone.todoWidget);
  await writeProgressWidgets();
  await HomeWidget.updateWidget(qualifiedAndroidName: Phone.progressWidget);
}
