import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/db_helper.dart';
import '../../../core/database/models/slide_item.dart';
import '../../../core/storage/local_file_service.dart';
import '../../dashboard/providers/subjects_provider.dart';
import '../../ocr/services/ocr_queue_service.dart';

/// Family provider loading ordered lecture slides for a given [subjectId].
final slidesBySubjectProvider = AsyncNotifierProvider.family<
    SlidesBySubjectNotifier, List<SlideItem>, int>(
  SlidesBySubjectNotifier.new,
);

class SlidesBySubjectNotifier extends FamilyAsyncNotifier<List<SlideItem>, int> {
  final List<SlideItem> _webPreviewSlides = [];

  @override
  Future<List<SlideItem>> build(int arg) async {
    if (kIsWeb) {
      if (_webPreviewSlides.isEmpty) {
        _webPreviewSlides.addAll([
          SlideItem(
            id: 1,
            subjectId: arg,
            topicLabel: 'Deadlock Prevention & Banker\'s Algorithm',
            imageRelPath: 'demo://slide_1',
            sortOrder: 0,
            revisionStatus: RevisionStatus.mastered,
            noteText: 'Prof said numerical is guaranteed in mid-sem.',
            capturedAt: 1,
          ),
          SlideItem(
            id: 2,
            subjectId: arg,
            topicLabel: 'Virtual Memory & Page Replacement',
            imageRelPath: 'demo://slide_2',
            sortOrder: 1,
            revisionStatus: RevisionStatus.reviseAgain,
            capturedAt: 2,
          ),
          SlideItem(
            id: 3,
            subjectId: arg,
            topicLabel: 'CPU Scheduling (MLFQ)',
            imageRelPath: 'demo://slide_3',
            sortOrder: 2,
            revisionStatus: RevisionStatus.pending,
            capturedAt: 3,
          ),
        ]);
      }
      return List<SlideItem>.from(_webPreviewSlides);
    }
    return DbHelper.instance.getSlidesForSubject(arg);
  }

  Future<void> refresh() async {
    if (kIsWeb) {
      state = AsyncData(List<SlideItem>.from(_webPreviewSlides));
      return;
    }
    state = AsyncData(await DbHelper.instance.getSlidesForSubject(arg));
  }

  /// Saves a captured JPEG to `app_vault/subjects/sub_{id}/slides/` and appends
  /// it to SQLite with `sort_order = MAX + 1`.
  Future<SlideItem> addCapturedSlide(File rawPhoto, {String topicLabel = ''}) async {
    final relPath = await LocalFileService.instance.saveSlideImage(
      subjectId: arg,
      sourceFile: rawPhoto,
    );
    final nextOrder = await DbHelper.instance.getNextSortOrder(arg);
    final inserted = await DbHelper.instance.insertSlide(
      SlideItem(
        subjectId: arg,
        topicLabel: topicLabel,
        imageRelPath: relPath,
        sortOrder: nextOrder,
        capturedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await refresh();
    ref.invalidate(subjectsProvider);
    OcrQueueService.instance.enqueueSlide(inserted, onIndexed: refresh);
    return inserted;
  }

  /// Optimistically reorders slides in memory and persists via atomic SQLite batch.
  Future<void> reorder(int oldIndex, int newIndex) async {
    final current = List<SlideItem>.from(state.valueOrNull ?? []);
    if (oldIndex < 0 || oldIndex >= current.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    if (newIndex < 0 || newIndex >= current.length) return;

    final moved = current.removeAt(oldIndex);
    current.insert(newIndex, moved);

    final reindexed = [
      for (var i = 0; i < current.length; i++) current[i].copyWith(sortOrder: i),
    ];

    state = AsyncData(reindexed);
    if (kIsWeb) {
      _webPreviewSlides
        ..clear()
        ..addAll(reindexed);
      return;
    }
    await DbHelper.instance.batchUpdateSortOrder(reindexed);
  }

  Future<void> updateTopicLabel(SlideItem slide, String topicLabel) async {
    if (kIsWeb) {
      final idx = _webPreviewSlides.indexWhere((s) => s.id == slide.id);
      if (idx != -1) {
        _webPreviewSlides[idx] =
            _webPreviewSlides[idx].copyWith(topicLabel: topicLabel.trim());
      }
      await refresh();
      return;
    }
    await DbHelper.instance.updateSlide(slide.copyWith(topicLabel: topicLabel.trim()));
    await refresh();
  }

  Future<void> updateNoteText(SlideItem slide, String noteText) async {
    if (kIsWeb) {
      final idx = _webPreviewSlides.indexWhere((s) => s.id == slide.id);
      if (idx != -1) {
        _webPreviewSlides[idx] =
            _webPreviewSlides[idx].copyWith(noteText: noteText.trim());
      }
      await refresh();
      return;
    }
    await DbHelper.instance.updateSlide(slide.copyWith(noteText: noteText.trim()));
    await refresh();
  }

  Future<SlideItem> addDemoSlide({
    String topicLabel = '',
    String? imageUrl,
  }) async {
    final nextOrder = _webPreviewSlides.length;
    final inserted = SlideItem(
      id: DateTime.now().millisecondsSinceEpoch,
      subjectId: arg,
      topicLabel:
          topicLabel.isEmpty ? 'Captured Slide ${nextOrder + 1}' : topicLabel,
      imageRelPath: imageUrl ?? 'demo://slide_${nextOrder + 1}',
      sortOrder: nextOrder,
      capturedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _webPreviewSlides.add(inserted);
    await refresh();
    return inserted;
  }

  Future<void> attachAudioMemo(SlideItem slide, String audioRelPath) async {
    if (slide.audioRelPath != null &&
        slide.audioRelPath != audioRelPath &&
        !slide.audioRelPath!.startsWith('demo://')) {
      await LocalFileService.instance.deleteRelativeFile(slide.audioRelPath);
    }

    if (kIsWeb) {
      final idx = _webPreviewSlides.indexWhere((s) => s.id == slide.id);
      if (idx != -1) {
        _webPreviewSlides[idx] =
            _webPreviewSlides[idx].copyWith(audioRelPath: audioRelPath);
      }
      await refresh();
      return;
    }
    await DbHelper.instance.updateSlide(slide.copyWith(audioRelPath: audioRelPath));
    await refresh();
  }

  Future<void> removeAudioMemo(SlideItem slide) async {
    if (slide.audioRelPath != null &&
        !slide.audioRelPath!.startsWith('demo://')) {
      await LocalFileService.instance.deleteRelativeFile(slide.audioRelPath);
    }

    if (kIsWeb) {
      final idx = _webPreviewSlides.indexWhere((s) => s.id == slide.id);
      if (idx != -1) {
        _webPreviewSlides[idx] =
            _webPreviewSlides[idx].copyWith(clearAudio: true);
      }
      await refresh();
      return;
    }
    await DbHelper.instance.updateSlide(slide.copyWith(clearAudio: true));
    await refresh();
  }

  Future<void> setRevisionStatus(SlideItem slide, RevisionStatus status) async {
    if (kIsWeb) {
      final idx = _webPreviewSlides.indexWhere((s) => s.id == slide.id);
      if (idx != -1) {
        _webPreviewSlides[idx] =
            _webPreviewSlides[idx].copyWith(revisionStatus: status);
      }
      await refresh();
      return;
    }
    await DbHelper.instance.updateSlide(slide.copyWith(revisionStatus: status));
    await refresh();
    ref.invalidate(subjectsProvider);
  }

  Future<void> deleteSlide(SlideItem slide) async {
    if (slide.id == null) return;
    if (kIsWeb) {
      _webPreviewSlides.removeWhere((s) => s.id == slide.id);
      await refresh();
      return;
    }
    await DbHelper.instance.deleteSlide(slide.id!);
    await LocalFileService.instance.deleteRelativeFile(slide.imageRelPath);
    await LocalFileService.instance.deleteRelativeFile(slide.audioRelPath);
    await refresh();
    ref.invalidate(subjectsProvider);
  }
}
