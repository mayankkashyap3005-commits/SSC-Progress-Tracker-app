import 'package:material_ui/material_ui.dart';

import '../data/store.dart';

class Palette {
  final String key, name;
  final Color bg, sidebar, card, input, border, text, muted, accent;
  final Gradient? bgGradient;
  final bool light;
  const Palette(this.key, this.name,
      {required this.bg,
      required this.sidebar,
      required this.card,
      required this.input,
      required this.border,
      required this.text,
      required this.muted,
      required this.accent,
      this.bgGradient,
      this.light = false});
}

const palettes = <Palette>[
  Palette('dark', 'Dark Pro',
      bg: Color(0xFF0B0B0F), sidebar: Color(0xFF131318), card: Color(0xFF17171D), input: Color(0xFF0F0F14),
      border: Color(0xFF26262E), text: Color(0xFFEFEFEF), muted: Color(0xFF9C9C9C), accent: Color(0xFF338CED)),
  Palette('light', 'Minimal Light',
      bg: Color(0xFFF4F6FB), sidebar: Color(0xFFFFFFFF), card: Color(0xFFFFFFFF), input: Color(0xFFF4F6FB),
      border: Color(0xFFE3E7EF), text: Color(0xFF191919), muted: Color(0xFF666666), accent: Color(0xFF257DE0), light: true),
  Palette('midnight', 'Midnight Blue',
      bg: Color(0xFF0A1628), sidebar: Color(0xFF0E1C33), card: Color(0xFF12223A), input: Color(0xFF0C1A2E),
      border: Color(0xFF1E3556), text: Color(0xFFE8F0FF), muted: Color(0xFF8FA6C8), accent: Color(0xFF4CC9F0)),
  Palette('purple', 'Purple Glass',
      bg: Color(0xFF3B1A6E), sidebar: Color(0x33000000), card: Color(0x1FFFFFFF), input: Color(0x26000000),
      border: Color(0x40FFFFFF), text: Color(0xFFFFFFFF), muted: Color(0xFFD5C4F0), accent: Color(0xFFE879F9),
      bgGradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3B1A6E), Color(0xFF7C2A8A)])),
  Palette('amoled', 'AMOLED Black',
      bg: Color(0xFF000000), sidebar: Color(0xFF000000), card: Color(0xFF000000), input: Color(0xFF0A0A0A),
      border: Color(0xFF262626), text: Color(0xFFFFFFFF), muted: Color(0xFF8A8A8A), accent: Color(0xFF22D3EE)),
  Palette('sakura', 'Sakura Pink',
      bg: Color(0xFFFFF1F4), sidebar: Color(0xFFFFFFFF), card: Color(0xFFFFFFFF), input: Color(0xFFFFF6F8),
      border: Color(0xFFF5D3DC), text: Color(0xFF3A1F2B), muted: Color(0xFF9A6B7C), accent: Color(0xFFE8618C), light: true),
  Palette('forest', 'Forest Night',
      bg: Color(0xFF0C1A14), sidebar: Color(0xFF10221A), card: Color(0xFF13281E), input: Color(0xFF0E1F17),
      border: Color(0xFF214433), text: Color(0xFFE6F4EC), muted: Color(0xFF8FB5A0), accent: Color(0xFF34D399)),
  Palette('sunset', 'Sunset Glow',
      bg: Color(0xFF2B1238), sidebar: Color(0x33000000), card: Color(0x24FFFFFF), input: Color(0x26000000),
      border: Color(0x40FFFFFF), text: Color(0xFFFFFFFF), muted: Color(0xFFFFD6C2), accent: Color(0xFFFF8A4C),
      bgGradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF3A1C71), Color(0xFFD76D77), Color(0xFFFFAF7B)])),
  Palette('ocean', 'Ocean Deep',
      bg: Color(0xFF042A3A), sidebar: Color(0x33000000), card: Color(0x1FFFFFFF), input: Color(0x26000000),
      border: Color(0x3DFFFFFF), text: Color(0xFFFFFFFF), muted: Color(0xFFB5E3F0), accent: Color(0xFF2DD4BF),
      bgGradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)])),
  Palette('latte', 'Coffee Latte',
      bg: Color(0xFFF5EFE6), sidebar: Color(0xFFFFFBF5), card: Color(0xFFFFFBF5), input: Color(0xFFF5EFE6),
      border: Color(0xFFE6D9C6), text: Color(0xFF3B2A1E), muted: Color(0xFF8A7360), accent: Color(0xFFB07845), light: true),
];

/// Accent colours the user can pick in theme customize.
const accentChoices = [
  Color(0xFF338CED), Color(0xFF8B5CF6), Color(0xFFE879F9), Color(0xFFE8618C), Color(0xFFEF4444),
  Color(0xFFFF8A4C), Color(0xFFF59E0B), Color(0xFF34D399), Color(0xFF14B8A6), Color(0xFF22D3EE),
];

String _pKey = '';
Palette? _pCache;

/// Current palette: chosen theme + the user's own accent colour and card see-through level.
Palette get P {
  final key = store.s<String>('theme', 'dark');
  final accent = store.s<num>('accentColor', 0).toInt();
  final glass = store.s<num>('cardGlass', 0).toDouble(); // 0 = theme default, 1..100 = see-through %
  final sig = '$key|$accent|$glass';
  if (sig == _pKey && _pCache != null) return _pCache!;
  final b = palettes.firstWhere((p) => p.key == key, orElse: () => palettes.first);
  Color card = b.card;
  if (glass > 0) card = b.card.withValues(alpha: (1 - glass / 100).clamp(0.08, 1.0) * b.card.a);
  _pCache = Palette(b.key, b.name,
      bg: b.bg, sidebar: b.sidebar, card: card, input: b.input, border: b.border, text: b.text, muted: b.muted,
      accent: accent == 0 ? b.accent : Color(accent), bgGradient: b.bgGradient, light: b.light);
  _pKey = sig;
  return _pCache!;
}

// Fixed colours (same in every theme)
const cRed = Color(0xFFEB6263);
const cAmber = Color(0xFFFBB315);
const cGreen = Color(0xFF0AAC23);
const cViolet = Color(0xFF9887EF);
const cPink = Color(0xFFE24D8B);
const subjectColors = [
  Color(0xFF338CED), Color(0xFFE76624), Color(0xFF00A888), Color(0xFFD28E05), Color(0xFFE24D8B), Color(0xFF9887EF),
  Color(0xFF14B8A6), Color(0xFFF97316), Color(0xFF84CC16), Color(0xFF06B6D4),
];
Color subjectColor(int i) => subjectColors[i % subjectColors.length];

Color levelColor(String? l) => l == 'weak' ? cRed : (l == 'good' ? cGreen : cAmber);
String levelName(String? l) => l == 'weak' ? 'Weak' : (l == 'good' ? 'Good' : 'Medium');
Color cutoffColor(int idx, int count) {
  if (count <= 1) return cGreen;
  if (idx == 0) return cRed;
  if (idx == count - 1) return cGreen;
  return cAmber;
}

String cutoffIcon(int idx, int count) => idx == 0 ? '✕' : (idx == count - 1 ? '🏆' : '★');

ThemeData buildTheme() {
  final p = P;
  final base = p.light ? ThemeData.light(useMaterial3: true) : ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    colorScheme: base.colorScheme.copyWith(primary: p.accent, secondary: p.accent, surface: p.card),
    textTheme: base.textTheme.apply(fontFamily: 'Inter', bodyColor: p.text, displayColor: p.text),
    dividerColor: p.border,
    dialogTheme: DialogThemeData(backgroundColor: p.light ? Colors.white : const Color(0xFF1D1D25)),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.light ? Colors.white : const Color(0xFF1D1D25)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: p.input,
      hintStyle: TextStyle(color: p.muted, fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.border)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.border)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: p.accent)),
    ),
  );
}
