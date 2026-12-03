import 'package:flutter/material.dart';

/// Core design tokens for Class Snap (Eye-relaxing Midnight Slate + Daylight Light).
abstract final class AppColors {
  // Dark Mode (Velvety midnight slate — low halation, high comfort for night study)
  static const darkCanvas = Color(0xFF0C0F16);
  static const darkSurface = Color(0xFF141925);
  static const darkSurfaceElevated = Color(0xFF1C2333);
  static const darkBorder = Color(0xFF273045);
  static const darkTextPrimary = Color(0xFFF1F5F9);
  static const darkTextMuted = Color(0xFF9AA6BA);

  // Light Mode (Soft cool paper — crisp & glare-free)
  static const lightCanvas = Color(0xFFF6F8FC);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE2E8F0);
  static const lightTextPrimary = Color(0xFF0F172A);
  static const lightTextMuted = Color(0xFF64748B);

  // Subject Pastel / Neon Accents (tuned for calm, balanced vibrance)
  static const indigo = Color(0xFF6B70F8);
  static const mint = Color(0xFF10B981);
  static const amber = Color(0xFFF59E0B);
  static const coral = Color(0xFFF43F5E);
  static const cyan = Color(0xFF06B6D4);

  // Frosted Glass Overlays
  static const glassOverlayDark = Color(0xCC131824);
  static const glassOverlayLight = Color(0xE0FFFFFF);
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
    '#6B70F8',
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
