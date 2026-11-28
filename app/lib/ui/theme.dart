import 'package:material_ui/material_ui.dart';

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

ThemeData lifafaTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: accent, surface: paper).copyWith(
    primary: accent,
    onPrimary: accentInk,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: inkSoft,
    outline: rule,
    outlineVariant: rule,
    surfaceContainerLowest: card,
    surfaceContainerLow: card,
    surfaceContainer: paper2,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, scaffoldBackgroundColor: paper);
  return base.copyWith(
    appBarTheme: const AppBarTheme(backgroundColor: paper, foregroundColor: ink, elevation: 0, scrolledUnderElevation: 0),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: rule)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: rule)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: rule)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: ink,
        side: const BorderSide(color: rule),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink).copyWith(
          headlineMedium: base.textTheme.headlineMedium?.copyWith(fontFamily: 'serif', color: ink, height: 1.15),
          headlineSmall: base.textTheme.headlineSmall?.copyWith(fontFamily: 'serif', color: ink),
        ),
    dividerTheme: const DividerThemeData(color: rule, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Section heading used across screens.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: inkSoft, letterSpacing: .2)),
      );
}
