import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/database/models/subject.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/bento_surface.dart';

/// Tactile Deep Midnight Bento card for a Subject Folder with animated ring
/// and Hero icon badge continuity.
class BentoSubjectCard extends StatelessWidget {
  const BentoSubjectCard({
    super.key,
    required this.subject,
    required this.index,
    required this.onTap,
    this.onLongPress,
  });

  final Subject subject;
  final int index;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  static IconData resolveIcon(String key) {
    return switch (key) {
      'cpu' => Icons.memory_rounded,
      'db' || 'database' => Icons.storage_rounded,
      'network' => Icons.hub_rounded,
      'math' => Icons.functions_rounded,
      'code' => Icons.terminal_rounded,
      _ => Icons.auto_stories_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.fromHex(subject.colorHex);
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    // Subtle asymmetric Bento height variation for visual rhythm
    final isTall = index % 3 == 0;
    final heroTag = 'subject_icon_${subject.id ?? index}';

    return SpringTactile(
      onTap: onTap,
      onLongPress: onLongPress,
      child: BentoGlowCard(
        accent: accent,
        minHeight: isTall ? 176 : 150,
        glowIntensity: isDark ? 0.14 : 0.09,
        child: SizedBox(
          height: isTall ? 144 : 118,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top Row: Hero subject icon badge + luminous accent pill
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Hero(
                    tag: heroTag,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: isDark ? 0.20 : 0.16),
                        borderRadius:
                            BorderRadius.circular(AppTheme.innerTileRadius),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.42),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        resolveIcon(subject.iconKey),
                        color: accent,
                        size: 20,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Text(
                      '${subject.masteredCount}/${subject.slideCount}',
                      style: AppTypography.tabular(
                        TextStyle(
                          color: accent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Bottom Row: Subject Title, Slide Count + Animated Progress Ring
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          subject.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(color: textPrimary, height: 1.2),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${subject.slideCount} ${subject.slideCount == 1 ? 'slide' : 'slides'}',
                          style: AppTypography.tabular(
                            Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: textMuted, fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _RevisionProgressRing(
                    progress: subject.revisionProgress,
                    percent: subject.revisionPercent,
                    accent: accent,
                    trackColor: border,
                    textColor: textPrimary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 40 * (index % 8)))
        .fadeIn(duration: 320.ms, curve: Curves.easeOutCubic)
        .scale(
          begin: const Offset(0.95, 0.95),
          end: const Offset(1, 1),
          duration: 340.ms,
          curve: Curves.easeOutCubic,
        )
        .slideY(
          begin: 0.06,
          end: 0,
          duration: 340.ms,
          curve: Curves.easeOutCubic,
        );
  }
}

class _RevisionProgressRing extends StatelessWidget {
  const _RevisionProgressRing({
    required this.progress,
    required this.percent,
    required this.accent,
    required this.trackColor,
    required this.textColor,
  });

  final double progress;
  final int percent;
  final Color accent;
  final Color trackColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 42,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress),
        duration: const Duration(milliseconds: 680),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _RingPainter(
              progress: value,
              accent: accent,
              trackColor: trackColor,
            ),
            child: Center(
              child: Text(
                '$percent%',
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.accent,
    required this.trackColor,
  });

  final double progress;
  final Color accent;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 3.4;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    final activePaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.accent != accent;
}
