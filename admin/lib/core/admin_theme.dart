import 'package:flutter/material.dart';

abstract final class AdminTheme {
  static const ink = Color(0xFF1B2737);
  static const orange = Color(0xFFE4470A);
  static const background = Color(0xFFFAF7F3);
  static const pale = Color(0xFFFFEFE6);
  static const accent = Color(0xFFFFD97D);

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: orange).copyWith(
      primary: orange,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
    ),
    scaffoldBackgroundColor: background,
    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: ink,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFEAE5E0)),
      ),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
        color: ink,
        fontSize: 30,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.7,
      ),
      titleLarge: TextStyle(
        color: ink,
        fontSize: 21,
        fontWeight: FontWeight.w700,
      ),
      bodyLarge: TextStyle(color: ink, fontSize: 17, height: 1.45),
      bodyMedium: TextStyle(color: ink, fontSize: 15, height: 1.4),
    ),
  );
}
