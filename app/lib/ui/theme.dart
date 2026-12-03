import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

// One family (Inter, from tvc_core) for headings and body.
// Same palette as the guest page (web/app/globals.css): warm paper, dark ink, sindoor red.
const paper = Color(0xFFF6EFE3);
const paper2 = Color(0xFFEFE5D4);
const card = Color(0xFFFBF7F0);
const ink = Color(0xFF2A1C12);
const inkSoft = Color(0xFF5C4A3C);
const rule = Color(0xFFDCCDB6);
const accent = Color(0xFF9E2A2B);
const accentInk = Color(0xFFFFF8F2);
const done = Color(0xFF3C6A3A);

const lifafaLight = TvcPalette(
  brightness: Brightness.light,
  primary: accent,
  onPrimary: accentInk,
  // Onboarding disc uses the container pair: deep red fill, light glyph (strong focal point).
  primaryContainer: accent,
  onPrimaryContainer: accentInk,
  secondary: Color(0xFF8A5A1E),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: paper2,
  onSecondaryContainer: ink,
  surface: paper,
  surfaceContainerLow: card,
  surfaceContainerHigh: paper2,
  onSurface: ink,
  onSurfaceVariant: inkSoft,
  outline: rule,
  outlineVariant: rule,
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  positive: done,
  info: Color(0xFF2563A8),
);

const lifafaDark = TvcPalette(
  brightness: Brightness.dark,
  primary: Color(0xFFFFB3AE),
  onPrimary: Color(0xFF561D1E),
  primaryContainer: Color(0xFF7A1F21),
  onPrimaryContainer: Color(0xFFFFDAD6),
  secondary: Color(0xFFE6BE8A),
  onSecondary: Color(0xFF3F2A08),
  secondaryContainer: Color(0xFF4A3516),
  onSecondaryContainer: Color(0xFFF7E3C4),
  surface: Color(0xFF1E1713),
  surfaceContainerLow: Color(0xFF28201A),
  surfaceContainerHigh: Color(0xFF332A22),
  onSurface: Color(0xFFF1E6D8),
  onSurfaceVariant: Color(0xFFC9B9A6),
  outline: Color(0xFF4A3E33),
  outlineVariant: Color(0xFF3A3028),
  error: Color(0xFFF2B8B5),
  onError: Color(0xFF601410),
  positive: Color(0xFF9CCB98),
  info: Color(0xFF8DB8F0),
);

/// Lifafa keeps its tighter radii: md 12 (buttons, inputs), lg 14 (cards).
TvcTokens _tokens(TvcPalette p) => TvcTokens.fromPalette(p).copyWith(radiusMd: 12, radiusLg: 14);

ThemeData _theme(TvcPalette p) => tvcTheme(p, tokens: _tokens(p), displayFamily: 'Inter', displayPackage: 'tvc_core');

ThemeData lifafaTheme() => _theme(lifafaLight);
/// Not wired into MaterialApp yet: screens still use the light constants (UI 2/2).
ThemeData lifafaDarkTheme() => _theme(lifafaDark);

/// Section heading used across screens.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurfaceVariant, letterSpacing: .2)),
      );
}
