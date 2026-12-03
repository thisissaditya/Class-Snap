import 'package:flutter/material.dart';

/// Core design tokens for Class Snap (dark-first Gen-Z Bento aesthetic).
abstract final class AppColors {
  // Dark Mode (Default — Deep Midnight Bento ergonomics, never pitch #000000)
  static const darkCanvas = Color(0xFF090B10);
  static const darkSurface = Color(0xFF121622);
  static const darkSurfaceElevated = Color(0xFF1A2030);
  static const darkBorder = Color(0xFF252C3D);
  static const darkTextPrimary = Color(0xFFF8FAFC);
  static const darkTextMuted = Color(0xFF94A3B8);

  // Light Mode Counterpart (Crisp, airy daylight)
  static const lightCanvas = Color(0xFFF8FAFC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE2E8F0);
  static const lightTextPrimary = Color(0xFF0F172A);
  static const lightTextMuted = Color(0xFF64748B);

  // Subject Pastel / Neon Accents
  static const indigo = Color(0xFF6366F1);
  static const mint = Color(0xFF10B981);
  static const amber = Color(0xFFF59E0B);
  static const coral = Color(0xFFF43F5E);
  static const cyan = Color(0xFF06B6D4);

  // Frosted Glass Overlays
  static const glassOverlayDark = Color(0xC2111622); // rgba(17, 22, 34, 0.76)
  static const glassOverlayLight = Color(0xD9FFFFFF); // rgba(255, 255, 255, 0.85)
  static const frostedGlassDark = glassOverlayDark;
  static const glassBorderDark = Color(0x28FFFFFF);

  static const List<Color> subjectPalette = [
    indigo,
    mint,
    amber,
    coral,
    cyan,
  ];

  static const List<String> subjectHexPalette = [
    '#6366F1',
    '#10B981',
    '#F59E0B',
    '#F43F5E',
    '#06B6D4',
  ];

  static const List<String> subjectPaletteHex = subjectHexPalette;

  static Color fromHex(String hex) {
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    if (cleaned.length == 8) {
      return Color(int.parse(cleaned, radix: 16));
    }
    return indigo;
  }
}
