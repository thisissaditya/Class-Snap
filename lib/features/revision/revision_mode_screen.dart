import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/database/models/slide_item.dart';
import '../../core/database/models/subject.dart';
import '../../core/storage/local_file_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_states.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/bento_surface.dart';
import '../dashboard/providers/subjects_provider.dart';
import '../folder_detail/providers/slides_provider.dart';
import '../slide_viewer/widgets/voice_note_bar.dart';

/// Phase 2: Focused Exam Revision Mode with active recall hints, contrast boost,
/// 5-min voice memo playback, and 1-tap mastery triage.
class RevisionModeScreen extends ConsumerStatefulWidget {
  const RevisionModeScreen({super.key, required this.subjectId});

  final int subjectId;

  @override
  ConsumerState<RevisionModeScreen> createState() => _RevisionModeScreenState();
}

class _RevisionModeScreenState extends ConsumerState<RevisionModeScreen> {
  int _index = 0;
  bool _includeMastered = false;
  bool _revealHint = false;
  bool _highContrastBoost = false;

  /// High-contrast lecture clarity color matrix (helps dim projector/chalkboards).
  static const ColorFilter _clarityMatrix = ColorFilter.matrix(<double>[
    1.28, 0, 0, 0, -28,
    0, 1.28, 0, 0, -28,
    0, 0, 1.28, 0, -28,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? [];
    final Subject? subject = subjects.cast<Subject?>().firstWhere(
          (s) => s?.id == widget.subjectId,
          orElse: () => null,
        );
    final accent = subject != null
        ? AppColors.fromHex(subject.colorHex)
        : AppColors.indigo;
    final slidesAsync = ref.watch(slidesBySubjectProvider(widget.subjectId));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        title: Text('${subject?.name ?? 'Exam'} Revision'),
        actions: [
          FilterChip(
            label: const Text('All Slides', style: TextStyle(fontSize: 12)),
            selected: _includeMastered,
            onSelected: (v) => setState(() {
              _includeMastered = v;
              _index = 0;
              _revealHint = false;
            }),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: _highContrastBoost
                ? 'Disable Clarity Boost'
                : 'Slide Clarity Contrast Boost',
            icon: Icon(
              Icons.contrast_rounded,
              color: _highContrastBoost ? AppColors.cyan : null,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _highContrastBoost = !_highContrastBoost);
            },
          ),
        ],
      ),
      body: slidesAsync.when(
        loading: () => const BentoListSkeleton(count: 2),
        error: (e, _) => StateFeedbackCard(
          icon: Icons.error_outline_rounded,
          accent: AppColors.coral,
          title: 'Could not start Revision Mode',
          subtitle: '$e',
        ),
        data: (allSlides) {
          if (allSlides.isEmpty) {
            return StateFeedbackCard(
              icon: Icons.photo_camera_outlined,
              accent: accent,
              title: 'No slides to revise yet',
              subtitle:
                  'Capture slides in this subject folder first, then launch Exam Revision Mode.',
              actionLabel: 'Back to Folder',
              onAction: () => context.pop(),
            );
          }

          final queue = _includeMastered
              ? allSlides
              : [
                  ...allSlides.where(
                    (s) => s.revisionStatus == RevisionStatus.reviseAgain,
                  ),
                  ...allSlides.where(
                    (s) => s.revisionStatus == RevisionStatus.pending,
                  ),
                ];

          if (queue.isEmpty) {
            return StateFeedbackCard(
              icon: Icons.verified_rounded,
              accent: AppColors.mint,
              title: 'Revision Queue Complete!',
              subtitle:
                  'All ${allSlides.length} slides in ${subject?.name ?? 'this subject'} are marked Mastered.',
              actionLabel: 'Review All Slides',
              onAction: () => setState(() {
                _includeMastered = true;
                _index = 0;
              }),
            );
          }

          final safeIdx = _index.clamp(0, queue.length - 1);
          final slide = queue[safeIdx];

          Future<void> markAndAdvance(RevisionStatus status) async {
            HapticFeedback.mediumImpact();
            await ref
                .read(slidesBySubjectProvider(widget.subjectId).notifier)
                .setRevisionStatus(slide, status);
            if (!mounted) return;
            setState(() {
              _revealHint = false;
              if (safeIdx + 1 < queue.length) {
                _index = safeIdx + 1;
              } else {
                _index = 0;
              }
            });
          }

          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  children: [
                    // Queue Progress Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Card ${safeIdx + 1} of ${queue.length} in queue',
                          style: AppTypography.tabular(
                            Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.15),
                            borderRadius:
                                BorderRadius.circular(AppTheme.pillRadius),
                          ),
                          child: Text(
                            slide.revisionStatus.label,
                            style: TextStyle(
                              color: accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Flashcard Canvas
                    Expanded(
                      child: BentoGlowCard(
                        accent: accent,
                        glowIntensity: isDark ? 0.12 : 0.06,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppTheme.innerTileRadius,
                                ),
                                child: InteractiveViewer(
                                  minScale: 1.0,
                                  maxScale: 3.5,
                                  child: _highContrastBoost
                                      ? ColorFiltered(
                                          colorFilter: _clarityMatrix,
                                          child: _buildSlideImage(slide, accent),
                                        )
                                      : _buildSlideImage(slide, accent),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Active Recall Reveal Bar
                            SpringTactile(
                              onTap: () =>
                                  setState(() => _revealHint = !_revealHint),
                              focusBorderRadius: AppTheme.innerTileRadius,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkSurfaceElevated
                                      : AppColors.lightCanvas,
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.innerTileRadius,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          _revealHint
                                              ? Icons.visibility_rounded
                                              : Icons.psychology_outlined,
                                          color: accent,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _revealHint
                                                ? (slide.topicLabel.isEmpty
                                                    ? 'Untitled Lecture Slide'
                                                    : slide.topicLabel)
                                                : 'Tap to reveal topic, notes & OCR',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ),
                                        Icon(
                                          _revealHint
                                              ? Icons.expand_less_rounded
                                              : Icons.expand_more_rounded,
                                        ),
                                      ],
                                    ),
                                    if (_revealHint) ...[
                                      if (slide.noteText.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          'Note: ${slide.noteText}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                        ),
                                      ],
                                      if (slide.ocrText.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          'OCR: ${slide.ocrText}',
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      VoiceNoteBar(
                                        slide: slide,
                                        onAttached: (rel) => ref
                                            .read(
                                              slidesBySubjectProvider(
                                                widget.subjectId,
                                              ).notifier,
                                            )
                                            .attachAudioMemo(slide, rel),
                                        onRemoved: () => ref
                                            .read(
                                              slidesBySubjectProvider(
                                                widget.subjectId,
                                              ).notifier,
                                            )
                                            .removeAudioMemo(slide),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Triage Action Dock
                    FrostedGlassPill(
                      padding: const EdgeInsets.all(6),
                      child: Row(
                        children: [
                          Expanded(
                            child: _RevisionActionChip(
                              label: 'Revise Again',
                              color: AppColors.amber,
                              icon: Icons.replay_rounded,
                              onTap: () =>
                                  markAndAdvance(RevisionStatus.reviseAgain),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _RevisionActionChip(
                              label: 'Skip / Next',
                              color: AppColors.indigo,
                              icon: Icons.skip_next_rounded,
                              onTap: () => setState(() {
                                _revealHint = false;
                                _index = (safeIdx + 1) % queue.length;
                              }),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _RevisionActionChip(
                              label: 'Mastered',
                              color: AppColors.mint,
                              icon: Icons.check_circle_rounded,
                              filled: true,
                              onTap: () =>
                                  markAndAdvance(RevisionStatus.mastered),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSlideImage(SlideItem slide, Color accent) {
    if (slide.imageRelPath.startsWith('blob:') ||
        slide.imageRelPath.startsWith('http')) {
      return Center(
        child: Image.network(slide.imageRelPath, fit: BoxFit.contain),
      );
    }
    if (slide.imageRelPath.startsWith('demo://')) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.22),
              AppColors.darkSurfaceElevated,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.slideshow_rounded, size: 64, color: accent),
              const SizedBox(height: 12),
              Text(
                _revealHint
                    ? slide.topicLabel
                    : 'Recall topic from memory, then tap below!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return FutureBuilder<File>(
      future: LocalFileService.instance.resolveRelativeFile(slide.imageRelPath),
      builder: (context, snap) {
        final file = snap.data;
        if (file == null || !file.existsSync()) {
          return const Center(child: Icon(Icons.broken_image_outlined));
        }
        return Center(child: Image.file(file, fit: BoxFit.contain));
      },
    );
  }
}

class _RevisionActionChip extends StatelessWidget {
  const _RevisionActionChip({
    required this.label,
    required this.color,
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  final String label;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return SpringTactile(
      onTap: onTap,
      focusBorderRadius: AppTheme.pillRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          border: Border.all(
            color: filled ? color : color.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: filled ? Colors.white : color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: filled ? Colors.white : color,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
