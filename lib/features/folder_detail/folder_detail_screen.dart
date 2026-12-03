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
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../dashboard/providers/subjects_provider.dart';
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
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
                  Icon(Icons.auto_awesome_rounded, color: AppColors.cyan, size: 14),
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
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.indigo,
        foregroundColor: Colors.white,
        onPressed: () {
          ref.read(selectedSubjectIdProvider.notifier).state = widget.subjectId;
          context.push('/camera');
        },
        child: const Icon(Icons.camera_alt_rounded),
      ),
      body: slidesAsync.when(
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
              // Sub-header & Filter Strip
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Text(
                  '${allSlides.length} Slides • Drag handle to set study order',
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
                      selected: _filterStatus == null,
                      onTap: () => setState(() => _filterStatus = null),
                    ),
                    const SizedBox(width: 8),
                    for (final status in RevisionStatus.values) ...[
                      _FilterPill(
                        label: status.label,
                        selected: _filterStatus == status,
                        onTap: () => setState(() => _filterStatus = status),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Main Content
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          allSlides.isEmpty
                              ? 'No slides yet. Tap the camera button to snap your first slide.'
                              : 'No slides match this filter.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    : _gridMode
                        ? GridView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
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
                                sequenceNumber: idx + 1,
                                onTap: () => context.push(
                                  '/viewer/${widget.subjectId}',
                                  extra: idx,
                                ),
                              );
                            },
                          )
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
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
                                      color: AppColors.indigo,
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
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SpringTactile(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.indigo.withValues(alpha: 0.16)
              : AppColors.darkSurface,
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          border: Border.all(
            color: selected ? AppColors.indigo : AppColors.darkBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected
                ? AppColors.indigo
                : AppColors.darkTextMuted,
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
    final seq = (index + 1).toString().padLeft(2, '0');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SpringTactile(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.darkSurface,
            borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
            border: Border.all(color: AppColors.darkBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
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
                  child: const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: AppColors.darkTextMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlideGridTile extends StatelessWidget {
  const _SlideGridTile({
    required this.slide,
    required this.sequenceNumber,
    required this.onTap,
  });

  final SlideItem slide;
  final int sequenceNumber;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final seq = sequenceNumber.toString().padLeft(2, '0');
    return SpringTactile(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
          border: Border.all(color: AppColors.darkBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.innerTileRadius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              _SlideThumbnail(
                relPath: slide.imageRelPath,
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
    );
  }
}

class _SlideThumbnail extends StatelessWidget {
  const _SlideThumbnail({
    required this.relPath,
    required this.width,
    required this.height,
  });

  final String relPath;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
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
              AppColors.indigo.withValues(alpha: 0.25),
              AppColors.darkSurfaceElevated,
            ],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.darkBorder),
        ),
        child: const Icon(
          Icons.slideshow_rounded,
          size: 22,
          color: AppColors.indigo,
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
            color: AppColors.darkCanvas,
            child: const Icon(
              Icons.image_outlined,
              color: AppColors.darkTextMuted,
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
