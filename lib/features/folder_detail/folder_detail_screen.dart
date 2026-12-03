import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/database/models/slide_item.dart';
import '../../core/database/models/subject.dart';
import '../../core/storage/local_file_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/bento_surface.dart';
import '../dashboard/providers/subjects_provider.dart';
import '../dashboard/widgets/bento_subject_card.dart';
import 'providers/slides_provider.dart';

/// Screen 4: Subject Folder Detail & Drag-to-Reorder View.
class FolderDetailScreen extends ConsumerStatefulWidget {
  const FolderDetailScreen({super.key, required this.subjectId});

  final int subjectId;

  @override
  ConsumerState<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends ConsumerState<FolderDetailScreen> {
  RevisionStatus? _filterStatus;
  bool _gridMode = false;

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider).valueOrNull ?? [];
    final Subject? subject = subjects.cast<Subject?>().firstWhere(
          (s) => s?.id == widget.subjectId,
          orElse: () => null,
        );
    final slidesAsync = ref.watch(slidesBySubjectProvider(widget.subjectId));
    final accent = subject != null
        ? AppColors.fromHex(subject.colorHex)
        : AppColors.indigo;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Hero(
              tag: 'subject_icon_${widget.subjectId}',
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                ),
                child: Icon(
                  BentoSubjectCard.resolveIcon(subject?.iconKey ?? 'book'),
                  color: accent,
                  size: 16,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                subject?.name ?? 'Subject Folder',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          SpringTactile(
            onTap: () {
              HapticFeedback.selectionClick();
              context.push('/assistant/${widget.subjectId}');
            },
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.cyan.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                border: Border.all(color: AppColors.cyan.withValues(alpha: 0.4)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    color: AppColors.cyan,
                    size: 14,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Ask Notes',
                    style: TextStyle(
                      color: AppColors.cyan,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: _gridMode ? 'List & Reorder View' : 'Grid View',
            icon: Icon(
              _gridMode ? Icons.view_agenda_outlined : Icons.grid_view_rounded,
              size: 20,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _gridMode = !_gridMode);
            },
          ),
        ],
      ),
      floatingActionButton: SpringTactile(
        onTap: () {
          ref.read(selectedSubjectIdProvider.notifier).state = widget.subjectId;
          context.push('/camera');
        },
        child: FrostedGlassPill(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: 15,
                ),
              ),
              const SizedBox(width: 9),
              Text(
                'Snap Slide',
                style: TextStyle(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      accent.withValues(alpha: isDark ? 0.12 : 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: slidesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading slides: $e')),
                data: (allSlides) {
              final filtered = _filterStatus == null
                  ? allSlides
                  : allSlides
                      .where((s) => s.revisionStatus == _filterStatus)
                      .toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                    child: Text(
                      '${allSlides.length} Slides · Drag handle to set study order',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _FilterPill(
                          label: 'All',
                          accent: accent,
                          selected: _filterStatus == null,
                          onTap: () => setState(() => _filterStatus = null),
                        ),
                        const SizedBox(width: 8),
                        for (final status in RevisionStatus.values) ...[
                          _FilterPill(
                            label: status.label,
                            accent: accent,
                            selected: _filterStatus == status,
                            onTap: () => setState(() => _filterStatus = status),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              allSlides.isEmpty
                                  ? 'No slides yet. Tap Snap Slide to capture your first slide.'
                                  : 'No slides match this filter.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          )
                        : _gridMode
                            ? GridView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 100),
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  childAspectRatio: 0.86,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (context, idx) {
                                  final slide = filtered[idx];
                                  return _SlideGridTile(
                                    slide: slide,
                                    accent: accent,
                                    sequenceNumber: idx + 1,
                                    onTap: () => context.push(
                                      '/viewer/${widget.subjectId}',
                                      extra: idx,
                                    ),
                                  );
                                },
                              )
                            : ReorderableListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 100),
                                buildDefaultDragHandles: false,
                                itemCount: filtered.length,
                                onReorderStart: (_) =>
                                    HapticFeedback.mediumImpact(),
                                onReorder: (oldIndex, newIndex) {
                                  if (_filterStatus != null) return;
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(
                                        slidesBySubjectProvider(widget.subjectId)
                                            .notifier,
                                      )
                                      .reorder(oldIndex, newIndex);
                                },
                                proxyDecorator: (child, index, animation) {
                                  return Material(
                                    color: Colors.transparent,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          AppTheme.innerTileRadius,
                                        ),
                                        border: Border.all(
                                          color: accent,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: child,
                                    ),
                                  );
                                },
                                itemBuilder: (context, idx) {
                                  final slide = filtered[idx];
                                  return _SlideReorderRow(
                                    key: ValueKey(slide.id ?? idx),
                                    slide: slide,
                                    index: idx,
                                    accent: accent,
                                    canDrag: _filterStatus == null,
                                    onTap: () => context.push(
                                      '/viewer/${widget.subjectId}',
                                      extra: idx,
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              );
            },
          ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return SpringTactile(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : surface,
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          border: Border.all(color: selected ? accent : border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? accent : muted,
          ),
        ),
      ),
    );
  }
}

class _SlideReorderRow extends StatelessWidget {
  const _SlideReorderRow({
    super.key,
    required this.slide,
    required this.index,
    required this.accent,
    required this.canDrag,
    required this.onTap,
  });

  final SlideItem slide;
  final int index;
  final Color accent;
  final bool canDrag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final seq = (index + 1).toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SpringTactile(
        onTap: onTap,
        child: BentoGlowCard(
          accent: accent,
          borderRadius: AppTheme.innerTileRadius,
          padding: const EdgeInsets.all(12),
          glowIntensity: isDark ? 0.08 : 0.05,
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                ),
                child: Text(
                  seq,
                  style: AppTypography.tabular(
                    TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Hero(
                tag: 'slide_${slide.id ?? index}',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: _SlideThumbnail(
                    relPath: slide.imageRelPath,
                    accent: accent,
                    width: 58,
                    height: 58,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slide.topicLabel.isEmpty
                          ? 'Lecture Slide #$seq'
                          : slide.topicLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          slide.revisionStatus.label,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontSize: 12),
                        ),
                        if (slide.hasNote) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.sticky_note_2_outlined,
                            size: 14,
                            color: AppColors.amber,
                          ),
                        ],
                        if (slide.hasAudio) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.graphic_eq_rounded,
                            size: 14,
                            color: AppColors.cyan,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (canDrag)
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 35 * (index % 8)))
        .fadeIn(duration: 280.ms, curve: Curves.easeOutCubic)
        .slideY(begin: 0.05, end: 0, duration: 280.ms);
  }
}

class _SlideGridTile extends StatelessWidget {
  const _SlideGridTile({
    required this.slide,
    required this.accent,
    required this.sequenceNumber,
    required this.onTap,
  });

  final SlideItem slide;
  final Color accent;
  final int sequenceNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final seq = sequenceNumber.toString().padLeft(2, '0');

    return SpringTactile(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
          border: Border.all(color: border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _SlideThumbnail(
                relPath: slide.imageRelPath,
                accent: accent,
                width: double.infinity,
                height: double.infinity,
              ),
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.frostedGlassDark,
                    borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                  ),
                  child: Text(
                    seq,
                    style: AppTypography.tabular(
                      const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 35 * (sequenceNumber % 8)))
        .fadeIn(duration: 280.ms)
        .scale(begin: const Offset(0.96, 0.96), end: const Offset(1, 1));
  }
}

class _SlideThumbnail extends StatelessWidget {
  const _SlideThumbnail({
    required this.relPath,
    required this.accent,
    required this.width,
    required this.height,
  });

  final String relPath;
  final Color accent;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurfaceElevated : AppColors.lightCanvas;
    final border = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    if (relPath.startsWith('blob:') || relPath.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          relPath,
          width: width,
          height: height,
          fit: BoxFit.cover,
        ),
      );
    }
    if (relPath.startsWith('demo://')) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.24),
              surface,
            ],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: border),
        ),
        child: Icon(
          Icons.slideshow_rounded,
          size: 22,
          color: accent,
        ),
      );
    }
    return FutureBuilder<File>(
      future: LocalFileService.instance.resolveRelativeFile(relPath),
      builder: (context, snapshot) {
        final file = snapshot.data;
        if (file == null || !file.existsSync()) {
          return Container(
            width: width,
            height: height,
            color: surface,
            child: Icon(
              Icons.image_outlined,
              color: muted,
            ),
          );
        }
        return Image.file(
          file,
          width: width,
          height: height,
          fit: BoxFit.cover,
        );
      },
    );
  }
}
