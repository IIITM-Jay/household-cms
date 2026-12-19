import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF1A1A2E);      // Deep obsidian slate (Urban Co feel)
  static const Color accent = Color(0xFF4F46E5);       // Crisp indigo for actions
  static const Color bg = Color(0xFFF6F7FB);           // Soft off-white canvas
  static const Color surface = Colors.white;
  static const Color border = Color(0xFFE5E7EB);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textMuted = Color(0xFF6B7280);

  static Color categoryColor(String category) {
    switch (category) {
      case 'WATER_LEAKAGE': return const Color(0xFF0284C7); // Sky Blue
      case 'SEWAGE':        return const Color(0xFF7C3AED); // Purple
      case 'ELECTRICITY':   return const Color(0xFFF59E0B); // Amber
      case 'STRUCTURAL':    return const Color(0xFFDC2626); // Red
      case 'GARBAGE':       return const Color(0xFF059669); // Emerald
      default:              return const Color(0xFF4B5563); // Slate
    }
  }

  static IconData categoryIcon(String category) {
    switch (category) {
      case 'WATER_LEAKAGE': return Icons.water_drop_rounded;
      case 'SEWAGE':        return Icons.plumbing_rounded;
      case 'ELECTRICITY':   return Icons.bolt_rounded;
      case 'STRUCTURAL':    return Icons.home_repair_service_rounded;
      case 'GARBAGE':       return Icons.delete_outline_rounded;
      default:              return Icons.build_circle_outlined;
    }
  }

  static String categoryLabel(String category) {
    switch (category) {
      case 'WATER_LEAKAGE': return 'Water Leakage';
      case 'SEWAGE':        return 'Sewage';
      case 'ELECTRICITY':   return 'Electricity';
      case 'STRUCTURAL':    return 'Structural';
      case 'GARBAGE':       return 'Garbage';
      default:              return 'Other';
    }
  }

  static Color statusBg(String status) {
    switch (status) {
      case 'SUBMITTED':     return const Color(0xFFDBEAFE);
      case 'TRIAGED':       return const Color(0xFFFEF3C7);
      case 'ASSIGNED':      return const Color(0xFFE0E7FF);
      case 'IN_PROGRESS':   return const Color(0xFFEDE9FE);
      case 'PENDING_PARTS': return const Color(0xFFFFEDD5);
      case 'RESOLVED':      return const Color(0xFFD1FAE5);
      case 'CLOSED':        return const Color(0xFFF3F4F6);
      case 'REOPENED':
      case 'CANCELLED':     return const Color(0xFFFEE2E2);
      default:              return const Color(0xFFF3F4F6);
    }
  }

  static Color statusFg(String status) {
    switch (status) {
      case 'SUBMITTED':     return const Color(0xFF1D4ED8);
      case 'TRIAGED':       return const Color(0xFFB45309);
      case 'ASSIGNED':      return const Color(0xFF4338CA);
      case 'IN_PROGRESS':   return const Color(0xFF6D28D9);
      case 'PENDING_PARTS': return const Color(0xFFC2410C);
      case 'RESOLVED':      return const Color(0xFF047857);
      case 'CLOSED':        return const Color(0xFF374151);
      case 'REOPENED':
      case 'CANCELLED':     return const Color(0xFFB91C1C);
      default:              return const Color(0xFF374151);
    }
  }

  static Color priorityColor(String priority) {
    switch (priority) {
      case 'EMERGENCY': return const Color(0xFFDC2626);
      case 'HIGH':      return const Color(0xFFEA580C);
      case 'MEDIUM':    return const Color(0xFF2563EB);
      default:          return const Color(0xFF6B7280);
    }
  }

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          primary: primary,
          surface: surface,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0.5,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: border),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
}
