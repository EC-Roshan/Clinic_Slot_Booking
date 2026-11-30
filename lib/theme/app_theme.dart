import 'package:flutter/material.dart';

class AppColors {
  // Brand & Text
  static const Color inkBlue = Color(0xFF152B3C);
  static const Color inkMuted = Color(0xFF4B5E6D);
  static const Color inkLight = Color(0xFF8A9BA8);

  // Primary Action
  static const Color deepTeal = Color(0xFF006B63);
  static const Color deepTealDark = Color(0xFF00524C);
  static const Color deepTealLight = Color(0xFFE6F3F2);

  // Surfaces & Borders
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF8FAFC);
  static const Color surfaceBorder = Color(0xFFE2E8F0);
  static const Color surfaceBorderSubtle = Color(0xFFF1F5F9);

  // Warning / Schedule Alerts (Warm Amber)
  static const Color amberWarning = Color(0xFFB45309);
  static const Color amberDark = Color(0xFF92400E);
  static const Color amberSurface = Color(0xFFFFFBEB);
  static const Color amberBorder = Color(0xFFFDE68A);

  // Success / Confirmed
  static const Color greenSuccess = Color(0xFF15803D);
  static const Color greenSurface = Color(0xFFF0FDF4);
  static const Color greenBorder = Color(0xFFBBF7D0);

  // Modern Semantic Aliases
  static const Color warmWhite = Color(0xFFFAFAF9);
  static const Color primaryTeal = Color(0xFF006B63);
  static const Color tealSurface = Color(0xFFE6F3F2);
  static const Color mutedInk = Color(0xFF4B5E6D);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color warningAmber = Color(0xFFB45309);
}

class AppTypography {
  static const TextStyle heading1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    color: AppColors.inkBlue,
    letterSpacing: -0.5,
  );

  static const TextStyle heading2 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.inkBlue,
    letterSpacing: -0.3,
  );

  static const TextStyle heading3 = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.inkBlue,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.inkBlue,
    height: 1.4,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppColors.inkBlue,
    height: 1.35,
  );

  static const TextStyle captionMedium = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.inkMuted,
  );
}

class AppSpacing {
  static const double xs = 8.0;
  static const double sm = 16.0;
  static const double md = 24.0;
  static const double lg = 32.0;
  static const double xl = 40.0;
  static const double xxl = 48.0;
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.surfaceSubtle,
      colorScheme: const ColorScheme.light(
        primary: AppColors.deepTeal,
        onPrimary: AppColors.surfaceWhite,
        surface: AppColors.surfaceWhite,
        onSurface: AppColors.inkBlue,
        error: Color(0xFFDC2626),
        onError: AppColors.surfaceWhite,
      ),
      fontFamily: 'Segoe UI',
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          height: 1.2,
        ),
        headlineMedium: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          height: 1.25,
        ),
        titleLarge: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.4,
        ),
        bodyMedium: TextStyle(
          color: AppColors.inkMuted,
          fontSize: 13,
          fontWeight: FontWeight.w400,
          height: 1.35,
        ),
        labelLarge: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surfaceWhite,
        foregroundColor: AppColors.inkBlue,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: AppColors.inkBlue,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: AppColors.inkBlue),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.deepTeal,
          foregroundColor: AppColors.surfaceWhite,
          minimumSize: const Size(64, AppSpacing.xxl), // 48px minimum height
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.inkBlue,
          minimumSize: const Size(64, AppSpacing.xxl), // 48px minimum height
          side: const BorderSide(color: AppColors.surfaceBorder, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceWhite,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.surfaceBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.surfaceBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.deepTeal, width: 2),
        ),
        labelStyle: const TextStyle(color: AppColors.inkMuted, fontSize: 14),
      ),
    );
  }
}
