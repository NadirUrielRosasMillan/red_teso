import 'package:flutter/material.dart';

/// Paleta de ConectaTEC Aprende: guinda institucional, escala de grises y blanco.
///
/// Los tonos guinda van de wine900 (casi negro vino) a wine50 (rosado
/// casi blanco). Los grises son neutros (sin tinte verde ni azul) para que
/// el guinda sea el unico color de la interfaz.
class CoursesColors {
  CoursesColors._();

  /// Modo oscuro del modulo. Lo controla NexusAppearance; los colores de
  /// abajo cambian segun este valor y las pantallas se reconstruyen.
  static bool dark = false;

  // ---- Marca (fijos en claro y oscuro): degradados, splash, heroes.
  static const Color brand900 = Color(0xFF3E0A1A);
  static const Color brand800 = Color(0xFF561026);
  static const Color brand700 = Color(0xFF6D1A36);
  static const Color brand600 = Color(0xFF86213F);
  static const Color brand500 = Color(0xFFA0304F);
  static const Color brand300 = Color(0xFFD9A6B4);
  static const Color brand200 = Color(0xFFEFD5DC);
  static const Color brand100 = Color(0xFFF7E9ED);
  static const Color brand50 = Color(0xFFFCF6F7);

  /// Texto e iconos sobre fondos de marca (siempre blanco).
  static const Color onBrand = Color(0xFFFFFFFF);

  /// Fondo oscuro fijo para etiquetas (por ejemplo "Borrador").
  static const Color inkFixed = Color(0xFF141214);

  static Color _p(int light, int night) => Color(dark ? night : light);

  // ---- Guinda segun el tema (texto, iconos, rellenos suaves).
  static Color get wine900 => _p(0xFF3E0A1A, 0xFFF4C9D6);
  static Color get wine800 => _p(0xFF561026, 0xFFEBB0C2);
  static Color get wine700 => _p(0xFF6D1A36, 0xFFE0899F);
  static Color get wine600 => _p(0xFF86213F, 0xFFB33C61);
  static Color get wine500 => _p(0xFFA0304F, 0xFFC9577B);
  static Color get wine300 => _p(0xFFD9A6B4, 0xFF7A3550);
  static Color get wine200 => _p(0xFFEFD5DC, 0xFF4E2333);
  static Color get wine100 => _p(0xFFF7E9ED, 0xFF35202A);
  static Color get wine50 => _p(0xFFFCF6F7, 0xFF261A1F);

  // ---- Grises
  static Color get ink => _p(0xFF141214, 0xFFF3F1F2);
  static Color get gray700 => _p(0xFF3B383A, 0xFFD3CFD1);
  static Color get muted => _p(0xFF6E6A6C, 0xFFA7A2A4);
  static Color get gray400 => _p(0xFFA6A2A4, 0xFF6E6A6C);
  static Color get line => _p(0xFFE6E3E4, 0xFF332F31);
  static Color get gray100 => _p(0xFFF4F3F3, 0xFF262325);
  static Color get background => _p(0xFFFAFAFA, 0xFF121011);

  /// Superficie de tarjetas (blanco en claro).
  static Color get white => _p(0xFFFFFFFF, 0xFF1C1A1B);

  static Color get primary => wine700;

  /// Fondo elegido por el profesor (pagina, parrafo, resaltado) adaptado al
  /// tema. En modo oscuro un fondo claro (menta, amarillo...) se vuelve un
  /// tono oscuro con un toque de ese color, para que el texto claro se lea.
  static Color surfaceFor(int argb) {
    final c = Color(argb);
    if (!dark || c.computeLuminance() < 0.35) return c;
    return Color.alphaBlend(c.withValues(alpha: 0.16), white);
  }

  /// Color de letra elegido por el profesor adaptado al tema. En modo oscuro
  /// el negro o los tonos muy oscuros pasan al color de texto normal.
  static Color textFor(int argb) {
    final c = Color(argb);
    if (!dark || c.computeLuminance() >= 0.12) return c;
    return ink;
  }

  /// Degradado principal (heroes, botones, splash).
  static const LinearGradient heroGradient = LinearGradient(
    colors: [brand900, brand700, brand600],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Sombra suave en capas para tarjetas con profundidad.
  static List<BoxShadow> depth(double t) => [
        BoxShadow(
          color: (dark ? const Color(0xFF000000) : brand900)
              .withValues(alpha: (dark ? 0.2 : 0.04) + 0.06 * t),
          blurRadius: 6 + 10 * t,
          offset: Offset(0, 2 + 4 * t),
        ),
        BoxShadow(
          color: const Color(0xFF141214)
              .withValues(alpha: (dark ? 0.25 : 0.03) + 0.07 * t),
          blurRadius: 18 + 28 * t,
          offset: Offset(0, 8 + 14 * t),
        ),
      ];
}

ThemeData coursesTheme() {
  final dark = CoursesColors.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: CoursesColors.brand700,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: dark ? CoursesColors.wine600 : CoursesColors.brand700,
    onPrimary: CoursesColors.onBrand,
    primaryContainer: CoursesColors.wine100,
    onPrimaryContainer: CoursesColors.wine900,
    secondary: CoursesColors.wine600,
    onSecondary: CoursesColors.onBrand,
    secondaryContainer: CoursesColors.wine100,
    onSecondaryContainer: CoursesColors.wine900,
    tertiary: CoursesColors.gray700,
    surface: CoursesColors.white,
    onSurface: CoursesColors.ink,
    surfaceTint: Colors.transparent,
    outline: CoursesColors.line,
    error: CoursesColors.wine800,
    onSurfaceVariant: CoursesColors.muted,
    surfaceContainerHighest: CoursesColors.gray100,
    surfaceContainerHigh: CoursesColors.gray100,
    surfaceContainer: CoursesColors.white,
    surfaceContainerLow: CoursesColors.white,
  );

  final roundedM = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    canvasColor: CoursesColors.white,
    cardColor: CoursesColors.white,
    dividerColor: CoursesColors.line,
    popupMenuTheme: PopupMenuThemeData(
      color: CoursesColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    colorScheme: scheme,
    scaffoldBackgroundColor: CoursesColors.background,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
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
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: CoursesColors.wine600,
      linearTrackColor: CoursesColors.wine100,
      circularTrackColor: CoursesColors.wine100,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor:
            dark ? CoursesColors.wine600 : CoursesColors.brand700,
        foregroundColor: CoursesColors.onBrand,
        disabledBackgroundColor: CoursesColors.gray100,
        minimumSize: const Size(48, 48),
        shape: roundedM,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ).copyWith(
        overlayColor: WidgetStatePropertyAll(
          CoursesColors.onBrand.withValues(alpha: 0.12),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor:
            dark ? CoursesColors.wine600 : CoursesColors.brand700,
        foregroundColor: CoursesColors.onBrand,
        shape: roundedM,
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CoursesColors.wine800,
        side: BorderSide(color: CoursesColors.wine300),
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
      backgroundColor: dark ? CoursesColors.wine600 : CoursesColors.brand700,
      foregroundColor: CoursesColors.onBrand,
      elevation: 6,
      highlightElevation: 10,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      side: BorderSide(color: CoursesColors.line),
    ),
    inputDecorationTheme: InputDecorationTheme(
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: CoursesColors.wine600, width: 1.6),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CoursesColors.onBrand
            : CoursesColors.gray400,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CoursesColors.wine600
            : CoursesColors.gray100,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: CoursesColors.wine700,
      unselectedLabelColor: CoursesColors.muted,
      indicatorColor: CoursesColors.wine600,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: CoursesColors.inkFixed,
      contentTextStyle: const TextStyle(color: CoursesColors.onBrand),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CoursesColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: CoursesColors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
  );
}
