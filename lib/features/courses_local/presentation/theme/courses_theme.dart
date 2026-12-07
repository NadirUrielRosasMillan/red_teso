import 'package:flutter/material.dart';

/// Paleta de Nexus Aprende: guinda institucional, escala de grises y blanco.
///
/// Los tonos guinda van de wine900 (casi negro vino) a wine50 (rosado
/// casi blanco). Los grises son neutros (sin tinte verde ni azul) para que
/// el guinda sea el unico color de la interfaz.
class CoursesColors {
  CoursesColors._();

  // Guinda
  static const Color wine900 = Color(0xFF3E0A1A);
  static const Color wine800 = Color(0xFF561026);
  static const Color wine700 = Color(0xFF6D1A36);
  static const Color wine600 = Color(0xFF86213F);
  static const Color wine500 = Color(0xFFA0304F);
  static const Color wine300 = Color(0xFFD9A6B4);
  static const Color wine200 = Color(0xFFEFD5DC);
  static const Color wine100 = Color(0xFFF7E9ED);
  static const Color wine50 = Color(0xFFFCF6F7);

  // Grises y negro
  static const Color ink = Color(0xFF141214);
  static const Color gray700 = Color(0xFF3B383A);
  static const Color muted = Color(0xFF6E6A6C);
  static const Color gray400 = Color(0xFFA6A2A4);
  static const Color line = Color(0xFFE6E3E4);
  static const Color gray100 = Color(0xFFF4F3F3);
  static const Color background = Color(0xFFFAFAFA);

  // Blanco
  static const Color white = Color(0xFFFFFFFF);

  static const Color primary = wine700;

  /// Degradado principal (heroes, botones, splash).
  static const LinearGradient heroGradient = LinearGradient(
    colors: [wine900, wine700, wine600],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Sombra suave en capas para tarjetas con profundidad.
  static List<BoxShadow> depth(double t) => [
        BoxShadow(
          color: wine900.withValues(alpha: 0.04 + 0.06 * t),
          blurRadius: 6 + 10 * t,
          offset: Offset(0, 2 + 4 * t),
        ),
        BoxShadow(
          color: ink.withValues(alpha: 0.03 + 0.07 * t),
          blurRadius: 18 + 28 * t,
          offset: Offset(0, 8 + 14 * t),
        ),
      ];
}

ThemeData coursesTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: CoursesColors.primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: CoursesColors.wine700,
    onPrimary: CoursesColors.white,
    primaryContainer: CoursesColors.wine100,
    onPrimaryContainer: CoursesColors.wine900,
    secondary: CoursesColors.wine600,
    onSecondary: CoursesColors.white,
    secondaryContainer: CoursesColors.wine100,
    onSecondaryContainer: CoursesColors.wine900,
    tertiary: CoursesColors.gray700,
    surface: CoursesColors.white,
    onSurface: CoursesColors.ink,
    surfaceTint: Colors.transparent,
    outline: CoursesColors.line,
    error: CoursesColors.wine800,
  );

  final roundedM = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: CoursesColors.background,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: CoursesColors.background,
      foregroundColor: CoursesColors.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: CoursesColors.ink,
        fontSize: 19,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: CoursesColors.wine600,
      linearTrackColor: CoursesColors.wine100,
      circularTrackColor: CoursesColors.wine100,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CoursesColors.wine700,
        foregroundColor: CoursesColors.white,
        disabledBackgroundColor: CoursesColors.gray100,
        minimumSize: const Size(48, 48),
        shape: roundedM,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ).copyWith(
        overlayColor: WidgetStatePropertyAll(
          CoursesColors.white.withValues(alpha: 0.12),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: CoursesColors.wine700,
        foregroundColor: CoursesColors.white,
        shape: roundedM,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CoursesColors.wine800,
        side: const BorderSide(color: CoursesColors.wine300),
        shape: roundedM,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: CoursesColors.wine700,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: CoursesColors.wine700,
      foregroundColor: CoursesColors.white,
      elevation: 6,
      highlightElevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      side: const BorderSide(color: CoursesColors.line),
    ),
    inputDecorationTheme: InputDecorationTheme(
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: CoursesColors.wine600, width: 1.6),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CoursesColors.white
            : CoursesColors.gray400,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CoursesColors.wine600
            : CoursesColors.gray100,
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: CoursesColors.wine700,
      unselectedLabelColor: CoursesColors.muted,
      indicatorColor: CoursesColors.wine600,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: CoursesColors.ink,
      contentTextStyle: const TextStyle(color: CoursesColors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CoursesColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: CoursesColors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
  );
}
