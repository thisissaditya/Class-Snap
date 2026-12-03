import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_theme.dart';

/// Deep Midnight Bento surface with a subtle top-left radial accent wash
/// and luminous hairline rim highlight in Dark Mode, while preserving crisp
/// tinted cards in Light Mode.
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
      constraints: minHeight != null ? BoxConstraints(minHeight: minHeight!) : null,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  accent.withValues(alpha: glowIntensity * 2.2),
                  baseBorder.withValues(alpha: 0.75),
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
                  center: const Alignment(-0.85, -0.85),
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
                      accent.withValues(alpha: 0.10),
                      baseSurface,
                    ),
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.05),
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
/// and top HUD bars. Avoid placing inside scrolling list items for 120Hz speed.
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
    final fill = isDark ? AppColors.glassOverlayDark : AppColors.glassOverlayLight;
    final rim = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.lightBorder.withValues(alpha: 0.9);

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
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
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
