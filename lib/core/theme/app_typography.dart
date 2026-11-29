import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

/// Geometric sans-serif type scale (`Plus Jakarta Sans` + `Inter`) with
/// tabular figures for slide counts, sequence numbers, and percentages.
abstract final class AppTypography {
  static TextTheme textTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final base = GoogleFonts.interTextTheme();
    return base.copyWith(
      headlineMedium: GoogleFonts.plusJakartaSans(
        color: primary,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      titleLarge: GoogleFonts.plusJakartaSans(
        color: primary,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        color: primary,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      bodyLarge: GoogleFonts.inter(
        color: primary,
        fontSize: 15,
        fontWeight: FontWeight.w400,
      ),
      bodyMedium: GoogleFonts.inter(
        color: muted,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
      ),
      labelLarge: GoogleFonts.inter(
        color: primary,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: GoogleFonts.inter(
        color: muted,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  static TextStyle tabularNumber({
    required Color color,
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
  }) {
    return GoogleFonts.inter(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle? tabular(TextStyle? base) {
    return base?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }
}
