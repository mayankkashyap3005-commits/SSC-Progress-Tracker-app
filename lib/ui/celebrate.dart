import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/motivation.dart';
import '../data/store.dart';
import '../logic/rules.dart';
import 'theme.dart';
import 'widgets/common.dart';

/// Short "Shabash!" pop with confetti and a vibration.
void celebrate(BuildContext context, [String? text]) {
  HapticFeedback.mediumImpact();
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late OverlayEntry e;
  e = OverlayEntry(builder: (_) => _Celebration(text ?? pick(congrats), () => e.remove()));
  overlay.insert(e);
}

class _Celebration extends StatefulWidget {
  final String text;
  final VoidCallback done;
  const _Celebration(this.text, this.done);
  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))
    ..forward().whenComplete(widget.done);
  final rnd = Random();
  late final parts = List.generate(36, (_) => (rnd.nextDouble() * 2 - 1, rnd.nextDouble() * -1.2 - .4, rnd.nextInt(6), rnd.nextDouble() * 6));

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const colors = [Color(0xFFFFC107), Color(0xFF22C55E), Color(0xFF338CED), Color(0xFFE879F9), Color(0xFFEF4444), Color(0xFF22D3EE)];
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: c,
        builder: (ctx, _) {
          final t = c.value;
          final size = MediaQuery.sizeOf(ctx);
          final pop = Curves.elasticOut.transform((t * 2).clamp(0.0, 1.0));
          final fade = t < .75 ? 1.0 : (1 - (t - .75) / .25);
          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Stack(children: [
              for (final p in parts)
                Positioned(
                  left: size.width / 2 + p.$1 * size.width * .45 * t,
                  top: size.height * .45 + (p.$2 * 420 * t) + 520 * t * t,
                  child: Transform.rotate(
                    angle: p.$4 + t * 8,
                    child: Container(width: 9, height: 14, decoration: BoxDecoration(color: colors[p.$3], borderRadius: BorderRadius.circular(2))),
                  ),
                ),
              Center(
                child: Transform.scale(
                  scale: .4 + .6 * pop,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
                    decoration: BoxDecoration(color: P.card.withValues(alpha: 1), borderRadius: BorderRadius.circular(20), border: Border.all(color: cAmber, width: 2), boxShadow: const [
                      BoxShadow(color: Color(0x66000000), blurRadius: 24),
                    ]),
                    child: Text(widget.text, style: ts(24, w: FontWeight.w800)),
                  ),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}

/// Tick a target from the app, with celebration when it gets done.
void tickTarget(BuildContext context, String id) {
  final was = store.get('targets', id)?['done'] == true;
  toggleTarget(id);
  if (!was) celebrate(context);
}

void tapStreak(BuildContext context) {
  if (checkInToday()) {
    celebrate(context, '🔥 ${streak()} din streak!');
  } else {
    toast(context, 'Aaj ka din streak mein count ho chuka hai 🔥');
  }
}
