import 'package:flutter/material.dart';

// ─────────────────────────────────────────────────────────
//  CrowdShield Dark Ops-Center Theme
// ─────────────────────────────────────────────────────────

/// Core color palette
class CS {
  CS._();

  // Backgrounds
  static const Color bg = Color(0xFF0A0E1A);
  static const Color bgCard = Color(0xFF111827);
  static const Color bgSurface = Color(0xFF1A1F33);
  static const Color bgElevated = Color(0xFF1F2541);

  // Accent
  static const Color accent = Color(0xFF00E5CC);
  static const Color accentDim = Color(0xFF00B8A3);
  static const Color accentGlow = Color(0x4000E5CC);

  // Risk
  static const Color riskHigh = Color(0xFFFF4060);
  static const Color riskHighGlow = Color(0x40FF4060);
  static const Color riskMedium = Color(0xFFFFAB40);
  static const Color riskMediumGlow = Color(0x40FFAB40);
  static const Color riskLow = Color(0xFF40E080);
  static const Color riskLowGlow = Color(0x4040E080);
  static const Color riskNone = Color(0xFF4A5568);

  // Text
  static const Color textPrimary = Color(0xFFF0F4FF);
  static const Color textSecondary = Color(0xFF94A3C8);
  static const Color textMuted = Color(0xFF5A6A8A);

  // Borders
  static const Color border = Color(0xFF2A3352);
  static const Color borderGlow = Color(0xFF3A4A72);

  /// Returns the risk color for a given level string.
  static Color riskColor(String? level) {
    switch (level) {
      case 'HIGH':
        return riskHigh;
      case 'MEDIUM':
        return riskMedium;
      case 'LOW':
        return riskLow;
      default:
        return riskNone;
    }
  }

  /// Returns a translucent glow color for the given risk level.
  static Color riskGlow(String? level) {
    switch (level) {
      case 'HIGH':
        return riskHighGlow;
      case 'MEDIUM':
        return riskMediumGlow;
      case 'LOW':
        return riskLowGlow;
      default:
        return Colors.transparent;
    }
  }

  /// Risk icon for a given level.
  static IconData riskIcon(String? level) {
    switch (level) {
      case 'HIGH':
        return Icons.error_rounded;
      case 'MEDIUM':
        return Icons.warning_amber_rounded;
      case 'LOW':
        return Icons.check_circle_rounded;
      default:
        return Icons.radio_button_unchecked;
    }
  }
}

// ─────────────────────────────────────────────────────────
//  Glassmorphic decoration helpers
// ─────────────────────────────────────────────────────────

/// A frosted-glass card decoration.
BoxDecoration glassCard({
  Color? borderColor,
  double borderRadius = 16,
  Color? color,
}) {
  return BoxDecoration(
    color: color ?? CS.bgCard.withValues(alpha: 0.65),
    borderRadius: BorderRadius.circular(borderRadius),
    border: Border.all(color: borderColor ?? CS.border, width: 1),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.25),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
    ],
  );
}

/// A subtle glow outline used for selected / active elements.
BoxDecoration glowBorder({
  required Color color,
  double radius = 16,
}) {
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
    boxShadow: [
      BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 16, spreadRadius: 2),
      BoxShadow(color: color.withValues(alpha: 0.10), blurRadius: 40, spreadRadius: 4),
    ],
  );
}

// ─────────────────────────────────────────────────────────
//  ThemeData builder
// ─────────────────────────────────────────────────────────

ThemeData crowdShieldTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: CS.bg,
    fontFamily: 'Segoe UI', // Windows native; falls back gracefully
    colorSchemeSeed: CS.accent,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: CS.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
      ),
      iconTheme: IconThemeData(color: CS.textSecondary),
    ),
    cardTheme: CardThemeData(
      color: CS.bgCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: CS.border),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: CS.bgSurface,
      side: const BorderSide(color: CS.border),
      labelStyle: const TextStyle(color: CS.textPrimary, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CS.bgSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CS.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CS.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CS.accent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: CS.textSecondary),
      hintStyle: const TextStyle(color: CS.textMuted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CS.accent,
        foregroundColor: CS.bg,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, letterSpacing: 0.5),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CS.accent,
        side: const BorderSide(color: CS.accent, width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: CS.textSecondary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CS.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: CS.border),
      ),
      titleTextStyle: const TextStyle(
        color: CS.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: CS.bgElevated,
      contentTextStyle: const TextStyle(color: CS.textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      behavior: SnackBarBehavior.floating,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: CS.bgElevated,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: CS.border),
      ),
      textStyle: const TextStyle(color: CS.textPrimary, fontSize: 12),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: CS.accent,
      linearTrackColor: CS.bgSurface,
    ),
    dividerTheme: const DividerThemeData(color: CS.border, thickness: 1),
  );
}
