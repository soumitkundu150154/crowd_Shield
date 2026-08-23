import 'package:flutter/material.dart';
import '../l10n/strings.dart';

class RiskStyle {
  static Color color(String level) {
    switch (level) {
      case 'HIGH':
        return const Color(0xFFE53935); // red
      case 'MEDIUM':
        return const Color(0xFFFB8C00); // orange
      default:
        return const Color(0xFF43A047); // green
    }
  }

  static String label(String level, AppStrings s) {
    switch (level) {
      case 'HIGH':
        return s.riskHigh;
      case 'MEDIUM':
        return s.riskMedium;
      default:
        return s.riskLow;
    }
  }
}
