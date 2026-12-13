import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Identidad visual de ConectaTEC: guinda institucional TecNM, dorado,
/// blanco, gris y negro.
class AppTheme {
  // --- Paleta Oficial ConectaTEC ---
  static const Color guinda = Color(0xFF691C32);
  static const Color guindaSecondary = Color(0xFF9F2241);
  static const Color dorado = Color(0xFFDDC9A3);
  static const Color textMuted = Color(0xFF6E6A6C);

  // --- Neutros (Blanco, Gris, Negro) ---
  static const Color bgWhite = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFF6F4F5);
  static const Color borderLight = Color(0xFFE6E3E4);
  static const Color textPrimaryLight = Color(0xFF141214);
  static const Color textSecondaryLight = textMuted;

  // --- Colores Principales del Tema ---
  static const Color primaryColor = guinda;
  static const Color secondaryColor = guindaSecondary;
  static const Color accentColor = dorado;

  static ThemeData get lightTheme {
    final scheme = ColorScheme.fromSeed(
      seedColor: guinda,
      brightness: Brightness.light,
      primary: guinda,
      onPrimary: Colors.white,
      secondary: guindaSecondary,
      onSecondary: Colors.white,
      tertiary: dorado,
      onTertiary: Colors.black,
      surface: Colors.white,
      onSurface: textPrimaryLight,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.white,
      textTheme: GoogleFonts.plusJakartaSansTextTheme(
        ThemeData.light().textTheme,
      ).apply(
        bodyColor: textPrimaryLight,
        displayColor: textPrimaryLight,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textPrimaryLight,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: borderLight),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: guinda,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: guinda,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: guinda,
          side: const BorderSide(color: guinda),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: guinda, width: 1.8),
        ),
        labelStyle: const TextStyle(color: textSecondaryLight),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: guinda,
        foregroundColor: Colors.white,
      ),
    );
  }

  static ThemeData get darkTheme => lightTheme;
}
