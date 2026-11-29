import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/database/models/subject.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

/// Tactile Gen-Z Bento card for a Subject Folder with animated progress ring.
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

  IconData _resolveIcon(String key) {
    return switch (key) {
      'cpu' => Icons.memory_rounded,
      'database' => Icons.storage_rounded,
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
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textMuted =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    // Subtle asymmetric Bento height variation for visual rhythm
    final isTall = index % 3 == 0;

    return SpringTactile(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        constraints: BoxConstraints(minHeight: isTall ? 174 : 148),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? surface : accent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          border: Border.all(color: border, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Row: Tinted subject icon badge + accent indicator bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius:
                        BorderRadius.circular(AppTheme.innerTileRadius),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    _resolveIcon(subject.iconKey),
                    color: accent,
                    size: 20,
                  ),
                ),
                Container(
                  width: 24,
                  height: 4,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Bottom Row: Subject Title, Slide Count + Circular Progress Ring
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                      const SizedBox(height: 6),
                      Text(
                        '${subject.slideCount} ${subject.slideCount == 1 ? 'slide' : 'slides'}',
                        style: AppTypography.tabular(
                          Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: textMuted),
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
    )
        .animate(delay: Duration(milliseconds: 45 * (index % 8)))
        .fadeIn(duration: 320.ms, curve: Curves.easeOutCubic)
        .slideY(
          begin: 0.08,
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
      width: 40,
      height: 40,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress),
        duration: const Duration(milliseconds: 600),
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
                    fontSize: 10,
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
    const strokeWidth = 3.2;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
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
