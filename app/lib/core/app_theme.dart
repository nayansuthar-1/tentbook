import 'package:flutter/material.dart';

abstract final class AppColors {
  static const canvas = Color(0xFFFAF7F3);
  static const surface = Colors.white;
  static const ink = Color(0xFF1B2737);
  static const muted = Color(0xFF667085);
  static const line = Color(0xFFEAE5E0);
  static const orange = Color(0xFFE4470A);
  static const orangeSoft = Color(0xFFFFEFE6);
  static const green = Color(0xFF167A46);
  static const greenSoft = Color(0xFFE5F7EA);
  static const red = Color(0xFFD92D20);
  static const redSoft = Color(0xFFFFECE9);
  static const blueSoft = Color(0xFFE6EFFD);
  static const lavenderSoft = Color(0xFFF3E9F7);
}

abstract final class AppLayout {
  static const desktopBreakpoint = 840.0;
  static const wideBreakpoint = 1160.0;
  static const maxContentWidth = 1120.0;
  static const touchTarget = 48.0;
}

abstract final class AppTheme {
  static ThemeData get light {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.orange,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.orange,
          onPrimary: Colors.white,
          surface: AppColors.surface,
          onSurface: AppColors.ink,
          error: AppColors.red,
        );

    final text = ThemeData.light().textTheme.apply(
      fontFamily: 'NotoSansDevanagari',
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'NotoSansDevanagari',
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.canvas,
      textTheme: text.copyWith(
        headlineMedium: const TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.w800,
          height: 1.25,
          color: AppColors.ink,
        ),
        titleLarge: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          height: 1.3,
          color: AppColors.ink,
        ),
        titleMedium: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
        bodyLarge: const TextStyle(
          fontSize: 16,
          height: 1.5,
          color: AppColors.ink,
        ),
        bodyMedium: const TextStyle(
          fontSize: 15,
          height: 1.45,
          color: AppColors.ink,
        ),
        labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          backgroundColor: AppColors.orange,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFamily: 'NotoSansDevanagari',
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          foregroundColor: AppColors.orange,
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFamily: 'NotoSansDevanagari',
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.line),
        ),
        labelStyle: const TextStyle(fontSize: 15, color: AppColors.muted),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        backgroundColor: Colors.white,
        indicatorColor: AppColors.orangeSoft,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
            fontFamily: 'NotoSansDevanagari',
          ),
        ),
        iconTheme: WidgetStateProperty.all(const IconThemeData(size: 23)),
      ),
      navigationRailTheme: const NavigationRailThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.orangeSoft,
        selectedIconTheme: IconThemeData(color: AppColors.orange),
      ),
    );
  }
}
