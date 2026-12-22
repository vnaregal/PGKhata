import 'package:flutter/material.dart';

/// Brand blue matches the logo; status colours meet 4.5:1 on light backgrounds.
class AppColors {
  AppColors._();
  static const brand = Color(0xFF1D4ED8);
  static const brandDark = Color(0xFF1E3A8A);
  static const brandLight = Color(0xFFE8EEFC);
  static const green = Color(0xFF1B873F);
  static const greenBg = Color(0xFFE6F4EA);
  static const red = Color(0xFFC62828);
  static const redBg = Color(0xFFFCE8E6);
  static const amber = Color(0xFFB26A00);
  static const amberBg = Color(0xFFFEF3E0);
  static const ink = Color(0xFF1B1F23);
  static const muted = Color(0xFF5F6B76);
  static const line = Color(0xFFE3E7EA);
  static const bg = Color(0xFFF4F6F7);
  static const neutralBg = Color(0xFFEEF1F3);
  static const whatsapp = Color(0xFF25D366);
  static const whatsappDark = Color(0xFF128C4A);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.brand,
    primary: AppColors.brand,
    onPrimary: Colors.white,
    error: AppColors.red,
    surface: Colors.white,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: Color(0xFFCFD6DB), width: 1.5),
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.brand,
      foregroundColor: Colors.white,
      elevation: 0,
      titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.brand, width: 1.5)),
      errorBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.red, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      labelStyle: const TextStyle(color: AppColors.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: AppColors.brand, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.brandLight,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
            color: s.contains(WidgetState.selected) ? AppColors.brand : AppColors.muted,
          )),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: AppColors.brand,
      checkmarkColor: Colors.white,
      secondaryLabelStyle: const TextStyle(color: Colors.white), // selected choice chips
      side: const BorderSide(color: AppColors.line),
    ),
  );
}
