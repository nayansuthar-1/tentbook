import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const ink = Color(0xFF17313A);
  static const teal = Color(0xFF087F70);
  static const softBackground = Color(0xFFF4F7F5);
  static const softTeal = Color(0xFFE4F4ED);
  static const warmYellow = Color(0xFFFFD97D);

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(seedColor: teal).copyWith(
      primary: teal,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: ink,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: softBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: softBackground,
        foregroundColor: ink,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFFE2EBE7)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: softTeal,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: ink,
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.7,
        ),
        titleLarge: TextStyle(color: ink, fontSize: 21, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: ink, fontSize: 17, height: 1.45),
        bodyMedium: TextStyle(color: ink, fontSize: 15, height: 1.4),
      ),
    );
  }
}
