import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const primary = Color(0xFF1a5c38);
  static const primaryDark = Color(0xFF134429);
  static const primaryLight = Color(0xFF2d7a4f);
  static const accent = Color(0xFFf5a623);
  static const green = Color(0xFF27ae60);
  static const red = Color(0xFFe74c3c);
  static const orange = Color(0xFFe67e22);
  static const bg = Color(0xFFf4f6f4);
  static const surface = Color(0xFFffffff);
  static const surface2 = Color(0xFFf0f4f0);
  static const surface3 = Color(0xFFe8ede8);
  static const text = Color(0xFF1a2e1a);
  static const text2 = Color(0xFF4a6a4a);
  static const text3 = Color(0xFF8aa08a);
  static const border = Color(0xFFd4e4d4);
}

ThemeData buildTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      surface: AppColors.surface,
    ),
    scaffoldBackgroundColor: AppColors.bg,
    textTheme: GoogleFonts.dmSansTextTheme().copyWith(
      displayLarge: GoogleFonts.syne(fontWeight: FontWeight.w800),
      displayMedium: GoogleFonts.syne(fontWeight: FontWeight.w700),
      headlineLarge: GoogleFonts.syne(fontWeight: FontWeight.w800),
      headlineMedium: GoogleFonts.syne(fontWeight: FontWeight.w700),
      titleLarge: GoogleFonts.syne(fontWeight: FontWeight.w700),
    ),
    useMaterial3: true,
  );
}
