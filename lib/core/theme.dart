import 'package:flutter/material.dart';

const accentColors = <Color>[
  Color(0xFF7C5CFF), // nova violet
  Color(0xFF00B8D9), // cyan
  Color(0xFFFF5CA8), // pink
  Color(0xFFFF8A3D), // orange
  Color(0xFF2ECC71), // green
  Color(0xFFFF4757), // red
];

ThemeData novaTheme({required bool dark, required Color accent}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    surface: dark ? const Color(0xFF0D0A1F) : const Color(0xFFF6F5FB),
    primary: accent,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? const Color(0xFF07031A) : const Color(0xFFF6F5FB),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF171233) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: dark ? Colors.white : const Color(0xFF171233),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF100B2A) : Colors.white,
      indicatorColor: accent.withValues(alpha: 0.22),
      labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      thumbColor: accent,
      overlayColor: accent.withValues(alpha: 0.2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF171233) : Colors.white,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dark ? const Color(0xFF14102E) : Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
  );
}

LinearGradient novaGradient(Color accent) => LinearGradient(
      colors: [accent, const Color(0xFF00D1FF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
