import 'package:material_ui/material_ui.dart';

import '../theme.dart';

TextStyle ts(double size, {FontWeight w = FontWeight.w400, Color? c, double? h, FontStyle? style, TextDecoration? deco}) =>
    TextStyle(fontFamily: 'Inter', fontSize: size, fontWeight: w, color: c ?? P.text, height: h, fontStyle: style, decoration: deco);

class SCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color, borderColor;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final bool isNew;
  const SCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.borderColor, this.gradient, this.onTap, this.isNew = false});

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? P.card) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? P.border),
      ),
      child: child,
    );
    final w = onTap == null ? box : InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: box);
    return w;
  }
}

class H3 extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const H3(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(child: Text(text.toUpperCase(), style: ts(11, w: FontWeight.w600, c: P.muted).copyWith(letterSpacing: 1.0))),
          if (trailing != null) trailing!,
        ]),
      );
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  final double size;
  const Pill(this.text, this.color, {super.key, this.size = 11});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: ts(size, w: FontWeight.w600, c: color), maxLines: 1, overflow: TextOverflow.ellipsis),
      );
}

class LevelPill extends StatelessWidget {
  final String? level;
  const LevelPill(this.level, {super.key});
  @override
  Widget build(BuildContext context) => Pill(levelName(level), levelColor(level));
}

class Btn extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color? color;
  final bool ghost, small, expand;
  const Btn(this.text, {super.key, this.onTap, this.color, this.ghost = false, this.small = false, this.expand = false});
  @override
  Widget build(BuildContext context) {
    final c = color ?? P.accent;
    final child = Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 10 : 14, vertical: small ? 6 : 10),
      decoration: BoxDecoration(
        color: ghost ? Colors.transparent : c,
        borderRadius: BorderRadius.circular(small ? 8 : 11),
        border: ghost ? Border.all(color: P.border) : null,
      ),
      alignment: expand ? Alignment.center : null,
      child: Text(text,
          textAlign: TextAlign.center,
          style: ts(small ? 12 : 13, w: FontWeight.w600, c: ghost ? P.muted : (c == cAmber ? Colors.black : Colors.white))),
    );
    return MouseRegion(
      cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: Opacity(opacity: onTap == null ? .5 : 1, child: child)),
    );
  }
}

class SmallChip extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final Color? bg, fg;
  const SmallChip(this.text, {super.key, this.onTap, this.bg, this.fg});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(color: bg ?? P.border, borderRadius: BorderRadius.circular(8)),
          child: Text(text, style: ts(11, c: fg ?? P.text)),
        ),
      );
}

class FilterChips extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;
  const FilterChips(this.options, this.selected, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (var i = 0; i < options.length; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: i == selected ? P.text : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: i == selected ? P.text : P.border),
              ),
              child: Text(options[i], style: ts(12, w: i == selected ? FontWeight.w600 : FontWeight.w400, c: i == selected ? (P.light ? Colors.white : Colors.black) : P.muted)),
            ),
          ),
      ]);
}

class Seg extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;
  final Color? activeColor;
  const Seg(this.options, this.selected, this.onChanged, {super.key, this.activeColor});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: P.input, borderRadius: BorderRadius.circular(10), border: Border.all(color: P.border)),
        child: Row(children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(color: i == selected ? (activeColor ?? P.accent) : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                  alignment: Alignment.center,
                  child: Text(options[i],
                      style: ts(12, w: i == selected ? FontWeight.w700 : FontWeight.w400, c: i == selected ? (activeColor == cAmber ? Colors.black : Colors.white) : P.muted)),
                ),
              ),
            ),
        ]),
      );
}

class Track extends StatelessWidget {
  final double value;
  final Color color;
  final double height;
  const Track(this.value, this.color, {super.key, this.height = 7});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: P.light ? const Color(0xFFEEF1F6) : const Color(0xFF2C2C36),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: value.clamp(0, 1).toDouble(), child: Container(color: color)),
        ),
      );
}

class StepperBox extends StatelessWidget {
  final String value;
  final VoidCallback onMinus, onPlus;
  final String? note;
  const StepperBox(this.value, this.onMinus, this.onPlus, {super.key, this.note});
  Widget _b(String t, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          width: 30, height: 30,
          decoration: BoxDecoration(color: P.border, borderRadius: BorderRadius.circular(8)),
          alignment: Alignment.center,
          child: Text(t, style: ts(16, w: FontWeight.w700)),
        ),
      );
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        _b('−', onMinus),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text(value, style: ts(20, w: FontWeight.w800))),
        _b('+', onPlus),
        if (note != null) Padding(padding: const EdgeInsets.only(left: 8), child: Text(note!, style: ts(11, c: P.muted))),
      ]);
}

class Lab extends StatelessWidget {
  final String text;
  const Lab(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 5), child: Text(text, style: ts(11, c: P.muted)));
}

class Ghost extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const Ghost(this.text, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          painter: _DashPainter(P.border),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            child: Text(text, style: ts(13, c: P.muted)),
          ),
        ),
      );
}

class _DashPainter extends CustomPainter {
  final Color c;
  _DashPainter(this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = c.withValues(alpha: 1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(11)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class Alert extends StatelessWidget {
  final String text;
  final Color color;
  const Alert(this.text, {super.key, this.color = cAmber});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12), border: Border.all(color: color.withValues(alpha: .35))),
        child: Text(text, style: ts(12.5, h: 1.45)),
      );
}

class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? sub;
  final List<Widget> actions;
  const PageHeader(this.title, {super.key, this.subtitle, this.sub, this.actions = const []});
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final titleCol = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: ts(narrow ? 21 : 24, w: FontWeight.w700)),
      if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: ts(12, c: P.muted))),
      if (sub != null) Padding(padding: const EdgeInsets.only(top: 6), child: sub!),
    ]);
    if (narrow) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        titleCol,
        if (actions.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Wrap(spacing: 8, runSpacing: 8, children: actions)),
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: titleCol),
      Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
    ]);
  }
}

class StatChip extends StatelessWidget {
  final String text;
  final Color? fg, bg, border;
  const StatChip(this.text, {super.key, this.fg, this.bg, this.border});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(color: bg ?? P.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: border ?? P.border)),
        child: Text(text, style: ts(13, c: fg)),
      );
}

/// Responsive grid: puts children in [cols] columns on wide screens, stacks on narrow.
class RGrid extends StatelessWidget {
  final List<Widget> children;
  final List<int>? flex;
  final double gap;
  final double breakpoint;
  const RGrid(this.children, {super.key, this.flex, this.gap = 14, this.breakpoint = 900});
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, c) {
      if (c.maxWidth < breakpoint) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]]
        ]);
      }
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(flex: flex?[i] ?? 1, child: children[i]),
          ]
        ]),
      );
    });
  }
}

Future<bool> confirm(BuildContext context, String text, {String yes = 'Haan, delete karo'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(text, style: ts(14)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Nahi')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes, style: const TextStyle(color: cRed))),
      ],
    ),
  );
  return r == true;
}

Future<String?> askText(BuildContext context, String title, {String initial = '', String hint = '', bool number = false}) async {
  final ctl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: ts(16, w: FontWeight.w700)),
      content: TextField(
        controller: ctl,
        autofocus: true,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(c, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Save')),
      ],
    ),
  );
}

void toast(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));

/// Scaffold with the theme background, used for pushed full-screen pages.
class BgScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  final List<Widget> actions;
  const BgScaffold({super.key, required this.title, required this.body, this.actions = const []});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: P.bgGradient == null ? P.bg : null, gradient: P.bgGradient),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            foregroundColor: P.text,
            title: Text(title, style: ts(17, w: FontWeight.w700)),
            actions: actions,
          ),
          body: body,
        ),
      );
}

/// Makes every widget that calls [watch] rebuild when data or sync state changes.
class StoreScope extends InheritedNotifier<Listenable> {
  const StoreScope({super.key, required Listenable super.notifier, required super.child});
}

void watch(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>();
