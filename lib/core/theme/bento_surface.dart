import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_motion.dart';
import 'app_theme.dart';

/// Eye-relaxing Midnight Bento & Daylight surface with subtle top-left radial
/// accent wash, luminous hairline border, hover highlight support, and soft
/// elevation in Light Mode.
class BentoGlowCard extends StatelessWidget {
  const BentoGlowCard({
    super.key,
    required this.accent,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = AppTheme.cardRadius,
    this.minHeight,
    this.glowIntensity = 0.14,
    this.highlighted = false,
  });

  final Color accent;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double? minHeight;
  final double glowIntensity;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseSurface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final baseBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final boost = highlighted ? 0.06 : 0.0;
    final reduced = AppMotion.reduceMotion(context);

    return AnimatedContainer(
      duration: reduced ? Duration.zero : AppMotion.hoverTransition,
      curve: AppMotion.easeOutCubic,
      constraints:
          minHeight != null ? BoxConstraints(minHeight: minHeight!) : null,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: isDark
            ? (highlighted
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.14),
                      blurRadius: 22,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null)
            : [
                BoxShadow(
                  color: accent.withValues(alpha: highlighted ? 0.14 : 0.07),
                  blurRadius: highlighted ? 22 : 16,
                  offset: Offset(0, highlighted ? 8 : 5),
                ),
              ],
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  accent.withValues(
                    alpha: ((glowIntensity + boost) * 2.2).clamp(0.0, 0.75),
                  ),
                  highlighted
                      ? accent.withValues(alpha: 0.25)
                      : baseBorder.withValues(alpha: 0.85),
                ]
              : [
                  accent.withValues(alpha: highlighted ? 0.45 : 0.26),
                  baseBorder,
                ],
        ),
      ),
      padding: const EdgeInsets.all(1),
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : AppMotion.hoverTransition,
        curve: AppMotion.easeOutCubic,
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius - 1),
          gradient: isDark
              ? RadialGradient(
                  center: const Alignment(-0.82, -0.82),
                  radius: 1.45,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: glowIntensity + boost),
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
                      accent.withValues(alpha: 0.08 + boost),
                      baseSurface,
                    ),
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.03 + boost * 0.5),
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
        ? Colors.white.withValues(alpha: 0.15)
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
