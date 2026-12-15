import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracker/data/store.dart';
import 'package:tracker/logic/pwidgets.dart';
import 'package:tracker/logic/rules.dart';
import 'package:tracker/main.dart';
import 'package:tracker/ui/pages/subjects.dart';

Future<void> boot(WidgetTester t) async {
  t.view.physicalSize = const Size(1400, 1800);
  t.view.devicePixelRatio = 1;
  SharedPreferences.setMockInitialValues({});
  await store.load();
  store.setSetting('onboarded', true);
  await t.pumpWidget(const App());
  await t.pump(const Duration(milliseconds: 100));
}

void testW(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (t) async {
      await body(t);
      await t.pump(const Duration(seconds: 5));
    });

void main() {
  testW('dashboard rebuilds when a target is ticked', (t) async {
    await boot(t);
    addTarget(todayKey, 'Polity padhna');
    await t.pump();
    expect(find.text('Polity padhna'), findsOneWidget);
    expect(find.text('0/1'), findsOneWidget);
    await t.tap(find.text('Polity padhna'));
    await t.pump();
    expect(find.text('1/1'), findsOneWidget);
  });

  testW('kanban shows chapters by status and drag status works', (t) async {
    await boot(t);
    final s = store.add('subjects', {'name': 'Reasoning', 'emoji': '🧩', 'order': 0});
    final c = store.add('chapters', {'subjectId': s, 'name': 'Coding Decoding', 'order': 0, 'status': 'ns'});
    // go to subjects page
    await t.tap(find.byTooltip('Subjects'));
    await t.pump();
    expect(find.text('Coding Decoding'), findsOneWidget);
    setChapterStatus(c, 'done');
    await t.pump();
    expect(store.get('chapters', c)!['doneAt'], isNotNull);
    expect(chapterCounts(s)['done'], 1);
    expect(find.textContaining('1 done'), findsOneWidget);
  });

  testW('mock level and badges', (t) async {
    await boot(t);
    store.add('mocks', {'name': 'M1', 'type': 'mock', 'date': todayKey, 'score': 165, 'total': 200});
    expect(levelFor(165)!['name'], 'Income Tax Inspector');
    expect(levelFor(140)!['name'], 'Clerk');
    expect(levelFor(20)!['name'], 'Not Selected');
    final nb = checkBadges();
    expect(nb.map((b) => b['id']), containsAll(['clerk', 'inspector']));
    await t.tap(find.byTooltip('Mocks'));
    await t.pump();
    expect(find.text('165/200'), findsOneWidget);
  });

  testW('every page builds without errors', (t) async {
    await boot(t);
    final s = store.add('subjects', {'name': 'Quant', 'order': 0});
    final c = store.add('chapters', {'subjectId': s, 'name': 'Percentage', 'order': 0});
    store.add('topics', {'chapterId': c, 'name': 'Basics', 'done': true, 'order': 0});
    store.add('mistakes', {'question': 'Q?', 'subjectId': s, 'chapterId': c, 'date': todayKey});
    store.add('exams', {'name': 'SSSC CGL', 'status': 'filled', 'fee': 100, 'examDate': dkey(today().add(const Duration(days: 40)))});
    store.add('chapters', {'subjectId': s, 'name': 'Ratio', 'order': 1, 'status': 'ns'});
    for (final name in ['Dashboard', 'Subjects', 'Plan kal', 'Mocks', 'Focus', 'Galtiyan', 'Settings', 'Exam forms', 'Widgets', 'Padhai Road']) {
      await t.tap(find.byTooltip(name));
      await t.pump();
      expect(t.takeException(), isNull, reason: name);
    }
    // chapter detail
    await t.tap(find.byTooltip('Subjects'));
    await t.pump();
    await t.tap(find.text('Percentage'));
    await t.pumpAndSettle();
    expect(find.text('Basics'), findsOneWidget);
    expect(t.takeException(), isNull);
    // a not-started chapter opens with one tap too
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Ratio'));
    await t.pumpAndSettle();
    expect(find.textContaining('Ratio'), findsWidgets);
    expect(find.byType(BackButton), findsOneWidget);
    expect(t.takeException(), isNull);
    // mistakes: subjects -> chapters -> chapter
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Galtiyan'));
    await t.pump();
    await t.tap(find.text('Quant').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Percentage').first);
    await t.pumpAndSettle();
    expect(find.text('Q?'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  test('streak tap, manual next revision, progress widgets', () async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    expect(streak(), 0);
    expect(checkInToday(), isTrue);
    expect(streak(), 1);
    expect(checkInToday(), isFalse);
    final s = store.add('subjects', {'name': 'GK', 'order': 0});
    final c = store.add('chapters', {'subjectId': s, 'name': 'Rivers', 'status': 'done', 'statusManual': true, 'doneAt': todayKey, 'order': 0});
    final want = today().add(const Duration(days: 3));
    store.update('chapters', c, {'nextRev': dkey(want)});
    expect(nextRevisionDate(store.get('chapters', c)!..['id'] = c), want);
    markRevised(c);
    expect(store.get('chapters', c)!['nextRev'], isNull);
    seedPWidgets();
    expect(pwidgets().length, 3);
    final syl = resolvePW(store.get('pwidgets', 'pw_syl')!);
    expect(syl.filled, 1);
    expect(syl.total, 1);
    final ex = resolvePW({'type': 'date', 'startDate': dkey(today().subtract(const Duration(days: 10))), 'endDate': dkey(today().add(const Duration(days: 20)))});
    expect(ex.total, 30);
    expect(ex.filled, 10);
    expect(ex.label, '20 din bache');
    expect(ex.toJson().containsKey('endMs'), isTrue);
  });

  test('revision 5/11/21 schedule, auto target, tick counts as revision', () async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    final s = store.add('subjects', {'name': 'GK', 'order': 0});
    final c = store.add('chapters', {
      'subjectId': s, 'name': 'Rivers', 'status': 'done', 'statusManual': true,
      'doneAt': today().subtract(const Duration(days: 5)).toIso8601String(),
    });
    expect(revIntervals(), [5, 11, 21]);
    expect(dkey(nextRevisionDate(store.all('chapters').first)!), todayKey);
    autoRevisionTargets();
    final tid = 'rev_${todayKey}_$c';
    expect(store.get('targets', tid), isNotNull);
    toggleTarget(tid);
    expect(store.get('chapters', c)!['revCount'], 1);
    // next stage is day 11 after done
    expect(daysBetween(today(), nextRevisionDate({...store.get('chapters', c)!, 'id': c})!), 6);
    // deleted auto target is not re-added
    store.delete('targets', tid);
    autoRevisionTargets();
    expect(store.get('targets', tid), isNull);
    // per subject override
    store.update('subjects', s, {'revIntervals': '3,7'});
    expect(revIntervals(s), [3, 7]);
  });

  test('custom badge', () async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    expect(badgeList().length, 8);
    store.put('badgedefs', 'b15', {'emoji': '🔥', 'name': '15 din', 'kind': 'streak', 'value': 1, 'order': 9});
    store.put('logs', todayKey, {'minutes': 300});
    expect(checkBadges().map((b) => b['id']), contains('b15'));
  });

  test('revision due after revDays', () async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    final s = store.add('subjects', {'name': 'GK', 'order': 0});
    final c = store.add('chapters', {
      'subjectId': s, 'name': 'Rivers', 'status': 'done', 'statusManual': true,
      'doneAt': today().subtract(const Duration(days: 8)).toIso8601String(),
    });
    expect(revisionDue().any((r) => r.chapter['id'] == c), isTrue);
    markRevised(c);
    markRevised(c); // day 5 and day 11 stages
    expect(revisionDue().any((r) => r.chapter['id'] == c), isFalse);
  });
}
