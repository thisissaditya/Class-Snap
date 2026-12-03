import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_theme.dart';

/// Eye-relaxing Midnight Bento & Daylight surface with subtle top-left radial
/// accent wash, luminous hairline border, and gentle depth shadow in Light Mode.
class BentoGlowCard extends StatelessWidget {
  const BentoGlowCard({
    super.key,
    required this.accent,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = AppTheme.cardRadius,
    this.minHeight,
    this.glowIntensity = 0.14,
  });

  final Color accent;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double? minHeight;
  final double glowIntensity;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseSurface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final baseBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      constraints:
          minHeight != null ? BoxConstraints(minHeight: minHeight!) : null,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: accent.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  accent.withValues(alpha: glowIntensity * 2.1),
                  baseBorder.withValues(alpha: 0.8),
                ]
              : [
                  accent.withValues(alpha: 0.28),
                  baseBorder,
                ],
        ),
      ),
      padding: const EdgeInsets.all(1),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius - 1),
          gradient: isDark
              ? RadialGradient(
                  center: const Alignment(-0.82, -0.82),
                  radius: 1.45,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: glowIntensity),
                      AppColors.darkSurfaceElevated,
                    ),
                    baseSurface,
                  ],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.08),
                      baseSurface,
                    ),
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.03),
                      baseSurface,
                    ),
                  ],
                ),
        ),
        child: child,
      ),
    );
  }
}

/// Arc-style frosted glass pill shell (`BackdropFilter`) for persistent docks
/// and top HUD bars.
class FrostedGlassPill extends StatelessWidget {
  const FrostedGlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(6),
    this.borderRadius = AppTheme.pillRadius,
    this.forceDark = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark || Theme.of(context).brightness == Brightness.dark;
    final fill =
        isDark ? AppColors.glassOverlayDark : AppColors.glassOverlayLight;
    final rim = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.lightBorder.withValues(alpha: 0.95);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(color: rim, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.08),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
