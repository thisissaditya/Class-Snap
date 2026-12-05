import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import '../../core/database/models/slide_item.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/bento_surface.dart';
import '../../core/widgets/vault_slide_image.dart';
import '../folder_detail/providers/slides_provider.dart';
import 'widgets/voice_note_bar.dart';

/// Screen 5: Full-Screen Slide Viewer + Collapsible Context Note & Audio Drawer.
class SlideViewerScreen extends ConsumerStatefulWidget {
  const SlideViewerScreen({
    super.key,
    required this.subjectId,
    this.initialIndex = 0,
  });

  final int subjectId;
  final int initialIndex;

  @override
  ConsumerState<SlideViewerScreen> createState() => _SlideViewerScreenState();
}

class _SlideViewerScreenState extends ConsumerState<SlideViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;
  bool _drawerExpanded = false;
  bool _clarityFilter = false;

  static const ColorFilter _clarityMatrix = ColorFilter.matrix(<double>[
    1.28, 0, 0, 0, -28,
    0, 1.28, 0, 0, -28,
    0, 0, 1.28, 0, -28,
    0, 0, 0, 1, 0,
  ]);

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slidesAsync = ref.watch(slidesBySubjectProvider(widget.subjectId));

    return Scaffold(
      backgroundColor: Colors.black,
      body: slidesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (slides) {
          if (slides.isEmpty) {
            return Center(
              child: TextButton(
                onPressed: () => context.pop(),
                child: const Text('No slides remaining — Go back'),
              ),
            );
          }

          final safeIdx = _currentIndex.clamp(0, slides.length - 1);
          final currentSlide = slides[safeIdx];

          return Stack(
            children: [
              // Pinch-Zoom PhotoViewGallery
              PhotoViewGallery.builder(
                pageController: _pageController,
                itemCount: slides.length,
                onPageChanged: (idx) {
                  setState(() => _currentIndex = idx);
                },
                builder: (context, idx) {
                  final slide = slides[idx];
                  return PhotoViewGalleryPageOptions.customChild(
                    minScale: PhotoViewComputedScale.contained,
                    maxScale: PhotoViewComputedScale.covered * 3.5,
                    heroAttributes: PhotoViewHeroAttributes(
                      tag: 'slide_${slide.id ?? idx}',
                    ),
                    child: ColorFiltered(
                      colorFilter: _clarityFilter
                          ? _clarityMatrix
                          : const ColorFilter.mode(
                              Colors.transparent,
                              BlendMode.dst,
                            ),
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: VaultSlideImage(
                            relPath: slide.imageRelPath,
                            accent: AppColors.indigo,
                            fit: BoxFit.contain,
                            emptyLabel: slide.topicLabel.isNotEmpty
                                ? slide.topicLabel
                                : 'Lecture Slide',
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              // Top Frosted Glass Overlay
              Positioned(
                top: MediaQuery.paddingOf(context).top + 10,
                left: 16,
                right: 16,
                child: FrostedGlassPill(
                  forceDark: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        onPressed: () => context.pop(),
                      ),
                      const Spacer(),
                      Text(
                        '${safeIdx + 1} / ${slides.length}',
                        style: AppTypography.tabular(
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: _clarityFilter
                            ? 'Normal Contrast'
                            : 'Lecture Clarity Boost',
                        icon: Icon(
                          Icons.contrast_rounded,
                          color: _clarityFilter ? AppColors.cyan : Colors.white,
                          size: 20,
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _clarityFilter = !_clarityFilter);
                        },
                      ),
                      IconButton(
                        tooltip: 'Delete Slide',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.coral,
                          size: 20,
                        ),
                        onPressed: () =>
                            _confirmDelete(context, currentSlide),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Frosted Glass Collapsible Context Sheet
              Positioned(
                left: 12,
                right: 12,
                bottom: MediaQuery.paddingOf(context).bottom + 12,
                child: FrostedGlassPill(
                  forceDark: true,
                  borderRadius: AppTheme.cardRadius,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _drawerExpanded = !_drawerExpanded);
                        },
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                currentSlide.topicLabel.isEmpty
                                    ? 'Tap to add topic title'
                                    : currentSlide.topicLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (!_drawerExpanded && currentSlide.hasAudio)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: InkWell(
                                  borderRadius:
                                      BorderRadius.circular(AppTheme.pillRadius),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _drawerExpanded = true);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          AppColors.indigo.withValues(alpha: 0.25),
                                      borderRadius: BorderRadius.circular(
                                        AppTheme.pillRadius,
                                      ),
                                      border: Border.all(
                                        color: AppColors.indigo
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.volume_up_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Voice',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: AppColors.indigo,
                                size: 18,
                              ),
                              onPressed: () =>
                                  _editTopicDialog(context, currentSlide),
                            ),
                            Icon(
                              _drawerExpanded
                                  ? Icons.keyboard_arrow_down_rounded
                                  : Icons.keyboard_arrow_up_rounded,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                      ),
                      if (_drawerExpanded) ...[
                        const SizedBox(height: 10),
                        VoiceNoteBar(
                          slide: currentSlide,
                          onAttached: (audioRelPath) {
                            ref
                                .read(
                                  slidesBySubjectProvider(widget.subjectId)
                                      .notifier,
                                )
                                .attachAudioMemo(currentSlide, audioRelPath);
                          },
                          onRemoved: () {
                            ref
                                .read(
                                  slidesBySubjectProvider(widget.subjectId)
                                      .notifier,
                                )
                                .removeAudioMemo(currentSlide);
                          },
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final st in RevisionStatus.values)
                              ChoiceChip(
                                label: Text(
                                  st.label,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                selected: currentSlide.revisionStatus == st,
                                onSelected: (_) {
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(
                                        slidesBySubjectProvider(
                                          widget.subjectId,
                                        ).notifier,
                                      )
                                      .setRevisionStatus(currentSlide, st);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () => _editTopicDialog(context, currentSlide),
                          child: Text(
                            currentSlide.noteText.isEmpty
                                ? 'Tap edit icon to add a study hint or sticky note...'
                                : currentSlide.noteText,
                            style: const TextStyle(
                              color: AppColors.darkTextMuted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editTopicDialog(BuildContext context, SlideItem slide) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final topicController = TextEditingController(text: slide.topicLabel);
    final noteController = TextEditingController(text: slide.noteText);
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: bg,
          title: const Text('Edit Slide Topic & Note'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: topicController,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Topic Title',
                    hintText: 'e.g. Deadlock Prevention',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  minLines: 3,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Study Hint / Sticky Note',
                    hintText: 'Key formula or professor emphasis...',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(slidesBySubjectProvider(widget.subjectId).notifier)
                    .updateTopicAndNote(
                      slide,
                      topicLabel: topicController.text,
                      noteText: noteController.text,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
    } finally {
      topicController.dispose();
      noteController.dispose();
    }
  }

  Future<void> _confirmDelete(BuildContext context, SlideItem slide) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: bg,
        title: const Text('Delete Slide?'),
        content: const Text(
          'This removes the slide from your private offline vault.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ref
          .read(slidesBySubjectProvider(widget.subjectId).notifier)
          .deleteSlide(slide);
    }
  }
}
