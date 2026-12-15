import 'package:material_ui/material_ui.dart';

import '../data/sync.dart';
import '../logic/rules.dart';
import 'pages/dashboard.dart';
import 'pages/exams.dart';
import 'pages/focus.dart';
import 'pages/mistakes.dart';
import 'pages/mocks.dart';
import 'pages/plan.dart';
import 'pages/road.dart';
import 'pages/settings.dart';
import 'pages/subjects.dart';
import 'pages/widgets.dart';
import '../platform/phone.dart';
import 'theme.dart';
import 'widgets/common.dart';

class NavItem {
  final String emoji, name;
  const NavItem(this.emoji, this.name);
}

const navItems = [
  NavItem('🏠', 'Dashboard'),
  NavItem('📚', 'Subjects'),
  NavItem('✅', 'Plan kal'),
  NavItem('🗺️', 'Mocks'),
  NavItem('⏱️', 'Focus'),
  NavItem('📕', 'Galtiyan'),
  NavItem('⚙️', 'Settings'),
  NavItem('📝', 'Exam forms'),
  NavItem('🧩', 'Widgets'),
  NavItem('🛣️', 'Padhai Road'),
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  static _ShellState? of(BuildContext c) => c.findAncestorStateOfType<_ShellState>();
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int page = (int.tryParse(Uri.base.queryParameters['page'] ?? '') ?? 0).clamp(0, 9);
  void go(int i) => setState(() => page = i);

  Widget _page() {
    switch (page) {
      case 0:
        return const DashboardPage();
      case 1:
        return const SubjectsPage();
      case 2:
        return const PlanPage();
      case 3:
        return const MocksPage();
      case 4:
        return const FocusPage();
      case 5:
        return const MistakesPage();
      case 7:
        return const ExamsPage();
      case 8:
        return const WidgetsPage();
      case 9:
        return const RoadPage();
      default:
        return const SettingsPage();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _badges();
      _onLaunch();
    });
    phone.launchUri.addListener(_onLaunch);
  }

  @override
  void dispose() {
    phone.launchUri.removeListener(_onLaunch);
    super.dispose();
  }

  /// App opened from a home-screen widget.
  void _onLaunch() {
    final u = phone.launchUri.value;
    if (u == null || !mounted) return;
    phone.launchUri.value = null;
    if (u.host == 'widgets') {
      go(8);
    } else if (u.host == 'addtarget') {
      go(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) quickAddTarget(context);
      });
    }
  }

  void _badges() {
    if (!mounted) return;
    autoRevisionTargets();
    final nb = checkBadges();
    for (final b in nb) {
      toast(context, '🎉 Naya badge unlock: ${b['emoji']} ${b['name']}');
    }
  }

  @override
  Widget build(BuildContext context) {
    watch(context);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = KeyedSubtree(key: ValueKey(page), child: _page());
    if (wide) {
      return Row(children: [
        Container(
          width: 84,
          color: P.sidebar,
          child: SafeArea(
            child: Column(children: [
              const SizedBox(height: 22),
              const Logo(size: 44),
              const SizedBox(height: 20),
              for (var i = 0; i < navItems.length; i++)
                Tooltip(
                  message: navItems[i].name,
                  child: GestureDetector(
                    onTap: () => go(i),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: i == page ? P.border : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                      child: Text(navItems[i].emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(child: body),
      ]);
    }
    // phone: bottom nav with 5 items, "More" holds the rest
    const main = [0, 1, 4, 8];
    final sel = main.contains(page) ? main.indexOf(page) : 4;
    return Column(children: [
      Expanded(child: body),
      Container(
        decoration: BoxDecoration(color: P.sidebar, border: Border(top: BorderSide(color: P.border))),
        child: SafeArea(
          top: false,
          child: Row(children: [
            for (var k = 0; k < 5; k++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => k < 4 ? go(main[k]) : _more(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(k < 4 ? navItems[main[k]].emoji : '☰', style: TextStyle(fontSize: 20, color: P.text)),
                      const SizedBox(height: 2),
                      Text(k < 4 ? navItems[main[k]].name : 'More', style: ts(10, c: k == sel ? P.accent : P.muted, w: k == sel ? FontWeight.w700 : FontWeight.w400)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    ]);
  }

  void _more(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final i in [9, 3, 2, 5, 7, 6])
            ListTile(
              leading: Text(navItems[i].emoji, style: const TextStyle(fontSize: 22)),
              title: Text(navItems[i].name, style: ts(15)),
              onTap: () {
                Navigator.pop(c);
                go(i);
              },
            ),
        ]),
      ),
    );
  }
}

class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * .28),
          gradient: const LinearGradient(colors: [Color(0xFF338CED), Color(0xFF9887EF)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        alignment: Alignment.center,
        child: Text('SS', style: ts(size * .36, w: FontWeight.w800, c: Colors.white)),
      );
}

/// Scrollable page body with standard padding.
class PageBody extends StatelessWidget {
  final List<Widget> children;
  const PageBody(this.children, {super.key});
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.fromLTRB(narrow ? 14 : 28, narrow ? 14 : 22, narrow ? 14 : 28, 28),
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 14), children[i]]
        ],
      ),
    );
  }
}

/// Header chip that shows sync / offline state.
class SyncChip extends StatelessWidget {
  const SyncChip({super.key});
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sync,
      builder: (c, _) {
        switch (sync.state) {
          case SyncState.synced:
            return const StatChip('☁️ Synced', fg: cGreen, border: Color(0x550AAC23));
          case SyncState.syncing:
            return StatChip('🔄 Sync ho raha hai…', fg: P.accent);
          case SyncState.offline:
            return const StatChip('📴 Offline · sab save ho raha hai', fg: cAmber, bg: Color(0x22FBB315), border: Color(0x55FBB315));
          case SyncState.local:
            return StatChip('📱 Sirf is device pe', fg: P.muted);
        }
      },
    );
  }
}
