import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppTheme {
  AppTheme._();

  // Pitch-Black OLED & Minimalist Dark Palette
  static const Color bgBlack = Color(0xFF000000);
  static const Color surfaceDark = Color(0xFF141619);
  static const Color surfaceElevated = Color(0xFF1C1F24);
  static const Color cardBorder = Color(0xFF24272C);

  // Brand & Status Accents
  static const Color brandBlue = Color(0xFF0D6EFD);
  static const Color statusGreen = Color(0xFF22C55E);
  static const Color statusGreenBg = Color(0x1F22C55E);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color dangerRed = Color(0xFFEF4444);

  // Typography Colors
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF9CA3AF);
  static const Color textMuted = Color(0xFF6B7280);

  // Reusable Card Decoration
  static BoxDecoration cardDecoration({double radius = 16, Color? color}) {
    return BoxDecoration(
      color: color ?? surfaceDark,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: cardBorder, width: 1),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgBlack,
      primaryColor: brandBlue,
      colorScheme: const ColorScheme.dark(
        primary: brandBlue,
        secondary: statusGreen,
        surface: surfaceDark,
        error: dangerRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgBlack,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: bgBlack,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      ),
      dividerColor: cardBorder,
    );
  }
}
